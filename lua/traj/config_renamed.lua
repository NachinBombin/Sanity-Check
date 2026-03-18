AddCSLuaFile();

if SERVER then
    util.AddNetworkString("traj_update_cvar");

    local IsValid = IsValid;
    local RunConsoleCommand = RunConsoleCommand;
    local TRAJ_CVARS = TRAJ_CVARS;
    local NULL = NULL;
    local get_convar = GetConVar;
    local next = next;

    local player_meta = FindMetaTable("Player");
    local is_superadmin = player_meta.IsSuperAdmin;

    local convar_meta = FindMetaTable("ConVar");
    local get_default = convar_meta.GetDefault;

    net.Receive("traj_update_cvar", function(len, ply)
        if not IsValid(ply) then 
            return;
        elseif not ply:IsSuperAdmin() then 
            ply:ChatPrint("You are not authorized to use this command.");
            return;
        end

        local cvar = net.ReadString();
        local value = net.ReadString();

        RunConsoleCommand(cvar, value);
    end);

    concommand.Add("traj_config_reset_cvars", function(ply, cmd, args)
        if ply ~= NULL and (not is_superadmin(ply)) then return; end
        for cvar_name, cvar_data in next, TRAJ_CVARS do
            RunConsoleCommand(cvar_name, get_default(cvar_data[1]));
        end

        print("reset all projectile cvars");
    end, nil, "Reset all projectile cvars");
end

if CLIENT then
    local surface = surface;
    local vgui = vgui;
    local concommand = concommand;
    local string = string;
    local color = Color;
    local tonumber = tonumber;
    local table = table;
    local math = math;
    local CONFIG_TYPES = CONFIG_TYPES;
    local HL2_WEAPON_CLASSES = HL2_WEAPON_CLASSES;
    local SURFACE_PROPS_PENETRATION = SURFACE_PROPS_PENETRATION;
    local RICOCHET_MAT_CHANCE_MULTIPLIERS = RICOCHET_MAT_CHANCE_MULTIPLIERS;
    local MAT_TYPE_NAMES = MAT_TYPE_NAMES;
    
    local THEME = {
        bg_dark = Color(30, 30, 35, 250),
        bg_lighter = Color(40, 40, 45, 255),
        header_bg = Color(20, 20, 25, 255),
        accent = Color(70, 130, 180), -- Steel Blue
        accent_hover = Color(90, 150, 200),
        text = Color(230, 230, 230),
        text_dim = Color(150, 150, 150),
        divider = Color(60, 60, 65)
    };

    local function CreateControl(parent, data)
        if data.type == "header" then
            local panel = vgui.Create("DPanel", parent);
            panel:SetTall(30);
            panel:Dock(TOP);
            panel:DockMargin(0, 5, 0, 5);
            panel.Paint = function(s, w, h)
                draw.SimpleText(data.label, "DermaDefaultBold", 0, h/2, THEME.accent, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
                draw.RoundedBox(0, 0, h-2, w, 2, THEME.divider)
            end
            return panel;
            
        elseif data.type == "bool" then
            local panel = vgui.Create("DPanel", parent);
            panel:SetTall(30);
            panel:Dock(TOP);
            panel:DockMargin(0, 0, 0, 2);
            panel.Paint = function(s, w, h) end

            local check = vgui.Create("DCheckBox", panel);
            check:SetPos(0, 7);
            --check:SetConVar(data.cvar);
            check:SetChecked(GetConVar(data.cvar):GetBool());
            check.OnChange = function(s, value)
                if data.client then RunConsoleCommand(data.cvar, value and "1" or "0"); return; end
                net.Start("traj_update_cvar");
                net.WriteString(data.cvar);
                net.WriteString(value and "1" or "0");
                net.SendToServer();
            end

            panel.UpdateValue = function(s)
                check:SetChecked(GetConVar(data.cvar):GetBool());
            end
            
            local label = vgui.Create("DLabel", panel);
            label:SetText(data.label);
            label:SetPos(25, 0);
            label:SetSize(650, 30);
            label:SetTextColor(THEME.text);
            
            return panel;

        elseif data.type == "float" then
            local panel = vgui.Create("DPanel", parent);
            panel:SetTall(40);
            panel:Dock(TOP);
            panel:DockMargin(0, 0, 0, 5);
            panel.Paint = function(s, w, h)
                draw.RoundedBox(4, 0, 0, w, h, THEME.bg_lighter)
            end

            local slider = vgui.Create("DNumSlider", panel);
            slider:Dock(FILL);
            slider:DockMargin(10, 0, 10, 0);
            slider:SetText(data.label);
            slider:SetMin(data.min);
            slider:SetMax(data.max);
            slider:SetDecimals(data.decimals);
            --slider:SetConVar(data.cvar);
            slider:SetValue(GetConVar(data.cvar):GetFloat());
            slider.OnValueChanged = function(s, value)
                if math.abs(GetConVar(data.cvar):GetFloat() - value) < 0.001 then return end
                
                timer.Create("traj_update_cvar_timer_" .. data.cvar, 0.25, 1, function()
                    net.Start("traj_update_cvar");
                    net.WriteString(data.cvar);
                    net.WriteString(tostring(value));
                    net.SendToServer();
                end);
            end

            slider.UpdateValue = function(s)
                if s.Slider:GetDragging() or s.TextArea:IsEditing() then return; end
                slider:SetValue(GetConVar(data.cvar):GetFloat());
            end
            
            slider.Label:SetTextColor(THEME.text)
            slider.TextArea:SetTextColor(THEME.text)
            
            return panel;
        elseif data.type == "color" then
            local panel = vgui.Create("DPanel", parent);
            panel:SetTall(160);
            panel:Dock(TOP);
            panel:DockMargin(0, 5, 0, 5);
            panel.Paint = function(s, w, h)
                draw.RoundedBox(4, 0, 0, w, h, THEME.bg_lighter)
            end

            local label = vgui.Create("DLabel", panel);
            label:SetText(data.label);
            label:SetTextColor(THEME.text);
            label:Dock(TOP);
            label:DockMargin(10, 5, 0, 0);

            local mixer = vgui.Create("DColorMixer", panel);
            mixer:Dock(FILL);
            mixer:DockMargin(10, 5, 10, 10);
            mixer:SetPalette(false);
            mixer:SetAlphaBar(false);
            mixer:SetWangs(true);
            
            local current_str = GetConVar(data.cvar):GetString();
            local parts = string.Split(current_str, " ");
            local init_col = color(tonumber(parts[1]) or 0, tonumber(parts[2]) or 0, tonumber(parts[3]) or 255);
            mixer:SetColor(init_col);

            mixer.ValueChanged = function(s, col)
                timer.Create("traj_update_cvar_timer_" .. data.cvar, 0.25, 1, function()
                    local val = string.format("%d %d %d", col.r, col.g, col.b);
                    net.Start("traj_update_cvar");
                    net.WriteString(data.cvar);
                    net.WriteString(val);
                    net.SendToServer();
                end);
            end

            mixer.UpdateValue = function(s)
                local current_str = GetConVar(data.cvar):GetString();
                local parts = string.Split(current_str, " ");
                local init_col = color(tonumber(parts[1]) or 0, tonumber(parts[2]) or 0, tonumber(parts[3]) or 255, parts[4] and tonumber(parts[4]) or 255);
                mixer:SetColor(init_col);
            end

            return panel;
        elseif data.type == "dropdown" then
            local panel = vgui.Create("DPanel", parent);
            panel:SetTall(40);
            panel:Dock(TOP);
            panel:DockMargin(0, 0, 0, 5);
            panel.Paint = function(s, w, h)
                draw.RoundedBox(4, 0, 0, w, h, THEME.bg_lighter);
            end

            local label = vgui.Create("DLabel", panel);
            label:SetText(data.label);
            label:Dock(LEFT);
            label:DockMargin(10, 0, 0, 0);
            label:SetWide(150);
            label:SetTextColor(THEME.text);

            local combo = vgui.Create("DComboBox", panel);
            combo:Dock(FILL);
            combo:DockMargin(10, 8, 10, 8);
            combo:SetTextColor(THEME.text);
            
            combo.Paint = function(s, w, h)
                draw.RoundedBox(4, 0, 0, w, h, THEME.bg_dark);
                if s:GetDisabled() then return end
                if s:IsHovered() then draw.RoundedBox(4, 0, 0, w, h, Color(255,255,255,10)) end
            end

            for idx, option in ipairs(data.options) do
                combo:AddChoice(option, idx - 1);
            end

            combo.OnSelect = function(s, index, value, data_val)
                local current_convar_val = GetConVar(data.cvar):GetInt();
                if current_convar_val == data_val then return; end

                if data.client then
                    RunConsoleCommand(data.cvar, tostring(data_val));
                else
                    net.Start("traj_update_cvar");
                    net.WriteString(data.cvar);
                    net.WriteString(tostring(data_val));
                    net.SendToServer();
                end
            end

            panel.UpdateValue = function(s)
                if combo:IsMenuOpen() then return; end
                
                local current_val = GetConVar(data.cvar):GetInt();
                combo:ChooseOptionID(current_val + 1);
            end
            
            panel:UpdateValue();

            return panel;
        end
    end

    local menu_tabs = {
        {
            name = "General",
            icon = "icon16/wrench.png",
            vars = {
                { type = "header", label = "Global Settings" },
                { type = "bool", cvar = "traj_projectiles_enabled", label = "Enable Projectiles" },
                { type = "bool", cvar = "traj_ricochet_enabled", label = "Enable Ricochet" },
                { type = "bool", cvar = "traj_drag_enabled", label = "Enable Drag" },
                { type = "bool", cvar = "traj_gravity_enabled", label = "Enable Gravity" },
                { type = "bool", cvar = "traj_damage_scaling", label = "Enable Damage Scaling" },
                { type = "bool", cvar = "traj_damage_dropoff_enabled", label = "Enable Damage Dropoff" },
                { type = "bool", cvar = "traj_disable_clientside_prediction", label = "Disable Clientside FireBullets Prediction (for debug)" },
                { type = "bool", cvar = "traj_use_firebullets", label = "Use FireBullets (might help resolve issues with some mods/missing decals)" },
                { type = "bool", cvar = "traj_wind_enabled", label = "Enable Wind (Experimental)" },
                { type = "bool", cvar = "traj_auto_calculate_speed", label = "Automatically Calculate Projectile Speed (Experimental)" },
                { type = "bool", cvar = "traj_blood_splatter_enabled", label = "Enable Blood Splatters" },
                { type = "float", cvar = "traj_speed_scale", label = "Speed Scale", min = 0.1, max = 5.0, decimals = 2 },
                { type = "float", cvar = "traj_weapon_damage_scale", label = "Damage Scale", min = 0.1, max = 5.0, decimals = 2 },
                { type = "float", cvar = "traj_penetration_power_scale", label = "Power Scale", min = 0.1, max = 5.0, decimals = 2 },
                { type = "float", cvar = "traj_damage_force_multiplier", label = "Damage Force Multiplier", min = 0.0, max = 50.0, decimals = 3 },
                { type = "float", cvar = "traj_npc_shootpos_forward", label = "NPC Shoot Position Forward Offset", min = 0.0, max = 200.0, decimals = 0 },
                --{ type = "float", cvar = "traj_blood_splatter_scale", label = "Blood Splatter Scale", min = 0.0, max = 10.0, decimals = 2 },
                { type = "bool", cvar = "traj_inherit_shooter_velocity", label = "Inherit Shooter Velocity" },
                { type = "bool", cvar = "traj_inherit_ground_entity_velocity", label = "Inherit Ground Entity Velocity (moving platforms)" },
                { type = "float", cvar = "traj_inherit_shooter_velocity_scale", label = "Velocity Inheritance Scale", min = 0.0, max = 2.0, decimals = 2 },
            }
        },
        {
            name = "Render",
            icon = "icon16/paintbrush.png",
            vars = {
                { type = "header", label = "Render Settings" },
                { type = "bool", cvar = "traj_render_enabled", label = "Enable Projectile Rendering", client = true },
                { type = "bool", cvar = "traj_render_disable_tracers", label = "Disable Tracers", client = true },
                { type = "bool", cvar = "traj_distance_scale_enabled", label = "Enable Distance Scaling", client = true },
                { type = "bool", cvar = "traj_render_wind_hud", label = "Enable Wind HUD", client = true },
                { type = "float", cvar = "traj_spawn_fade_distance", label = "Trail Fade Distance", min = 0.0, max = 1000.0, decimals = 0, client = true },
                { type = "float", cvar = "traj_spawn_fade_time", label = "Trail Fade Time", min = 0.0, max = 2.0, decimals = 2, client = true },
                { type = "float", cvar = "traj_spawn_offset", label = "Spawn Trail Offset", min = 0.0, max = 200.0, decimals = 0, client = true },
                { type = "float", cvar = "traj_spawn_offset_max_dist", label = "Spawn Offset Max Distance", min = 0.0, max = 500.0, decimals = 0, client = true },
                { type = "float", cvar = "traj_min_trail_length", label = "Min Trail Length", min = 0.0, max = 100.0, decimals = 0, client = true },
                { type = "float", cvar = "traj_distance_scale_start", label = "Scale Start Distance", min = 0.0, max = 10000.0, decimals = 0, client = true },
                { type = "float", cvar = "traj_distance_scale_max", label = "Max Scale Multiplier", min = 1.0, max = 10.0, decimals = 2, client = true },
                { type = "float", cvar = "traj_render_min_distance", label = "Min Render Distance", min = 0.0, max = 1000.0, decimals = 0, client = true },
                { type = "float", cvar = "traj_max_interp_distance", label = "Max Interpolation Distance", min = 0.0, max = 10000.0, decimals = 0, client = true },
                { type = "float", cvar = "traj_max_interp_camera_distance", label = "Max Distance to Camera to Interpolate", min = 0.0, max = 50000.0, decimals = 0, client = true },
            }
        },
        {
            name = "Penetration",
            icon = "icon16/arrow_in.png",
            vars = {
                { type = "header", label = "Mechanics" },
                { type = "float", cvar = "traj_penetration_power_scale", label = "Power Scale", min = 0.1, max = 5.0, decimals = 2 },
                { type = "header", label = "Costs & Taxes" },
                { type = "float", cvar = "traj_penetration_power_cost_multiplier", label = "Power Cost Multiplier", min = 0.0, max = 5.0, decimals = 2 },
                { type = "float", cvar = "traj_penetration_entry_cost_multiplier", label = "Entry Cost Multiplier", min = 0.0, max = 5.0, decimals = 2 },
                { type = "float", cvar = "traj_penetration_exit_cost_multiplier", label = "Exit Cost Multiplier", min = 0.0, max = 5.0, decimals = 2 },
                { type = "float", cvar = "traj_penetration_dmg_tax_per_unit", label = "Damage Tax (Per Unit)", min = 0.0, max = 10.0, decimals = 1 },
                { type = "header", label = "Thin Material Optimization" },
                { type = "float", cvar = "traj_penetration_thin_material_threshold", label = "Thin Material Threshold (Units)", min = 0.0, max = 100.0, decimals = 0 },
                { type = "float", cvar = "traj_penetration_thin_material_scale", label = "Thin Material Min Scale", min = 0.0, max = 1.0, decimals = 2 },
                { type = "header", label = "Exit Trace Settings" },
                { type = "float", cvar = "traj_penetration_trace_to_exit_max_distance", label = "Max Trace Distance (Units)", min = 0.0, max = 1000.0, decimals = 0 },
                { type = "float", cvar = "traj_penetration_trace_to_exit_step_size", label = "Trace Step Size (Units)", min = 0.0, max = 30.0, decimals = 1 },
            }
        },
        {
            name = "Ricochet",
            icon = "icon16/arrow_rotate_clockwise.png",
            custom_draw = function(parent)
                local scroll = vgui.Create("DScrollPanel", parent);
                scroll:Dock(FILL);
                scroll:DockPadding(10, 10, 10, 10);
                local standard_vars = {
                    { type = "header", label = "Logic" },
                    { type = "bool", cvar = "traj_ricochet_enabled", label = "Enable Ricochet" },
                    { type = "float", cvar = "traj_ricochet_chance", label = "Ricochet Chance", min = 0.0, max = 1.0, decimals = 2 },
                    { type = "float", cvar = "traj_ricochet_spread", label = "Spread", min = 0.0, max = 1.0, decimals = 2 },
                    { type = "header", label = "Multipliers" },
                    { type = "float", cvar = "traj_ricochet_speed_multiplier", label = "Speed Multiplier", min = 0.0, max = 1.0, decimals = 2 },
                    { type = "float", cvar = "traj_ricochet_damage_multiplier", label = "Damage Multiplier", min = 0.0, max = 1.0, decimals = 2 },
                };

                if CreateControl then 
                    for _, var_data in ipairs(standard_vars) do
                        CreateControl(scroll, var_data);
                    end
                end

                local header = vgui.Create("DPanel", scroll);
                header:SetTall(30);
                header:Dock(TOP);
                header:DockMargin(0, 15, 0, 5);
                header.Paint = function(s, w, h)
                    draw.SimpleText("Material Chance Multipliers", "DermaDefaultBold", 0, h/2, THEME.accent, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER);
                    draw.RoundedBox(0, 0, h-2, w, 2, THEME.divider);
                end

                local sorted_mats = {};
                for name, val in pairs(RICOCHET_MAT_CHANCE_MULTIPLIERS) do
                    table.insert(sorted_mats, { name = name, val = val });
                end
                table.sort(sorted_mats, function(a, b) return a.name < b.name end);

                for idx, mat_data in ipairs(sorted_mats) do
                    local panel = vgui.Create("DPanel", scroll);
                    panel:SetTall(40);
                    panel:Dock(TOP);
                    panel:DockMargin(0, 0, 0, 5);
                    panel.Paint = function(s, w, h)
                        draw.RoundedBox(4, 0, 0, w, h, THEME.bg_lighter)
                    end

                    local slider = vgui.Create("DNumSlider", panel);
                    slider:Dock(FILL);
                    slider:DockMargin(10, 0, 10, 0);
                    slider:SetText(mat_data.name);
                    slider:SetMin(0.0);
                    slider:SetMax(1.0);
                    slider:SetDecimals(2);
                    slider:SetValue(mat_data.val);
                    
                    slider.Label:SetTextColor(THEME.text);
                    slider.Label:SetWide(150);
                    slider.TextArea:SetTextColor(THEME.text);

                    slider.OnValueChanged = function(s, value)
                        timer.Create("traj_ric_mat_update_" .. mat_data.name, 0.25, 1, function()
                            RunConsoleCommand("traj_ricochet_surfaceprop_update", mat_data.name, tostring(math.Round(value, 2)));
                        end);
                    end
                end
            end
        },
        {
            name = "Physics",
            icon = "icon16/world.png",
            vars = {
                { type = "header", label = "Drag" },
                { type = "bool", cvar = "traj_drag_enabled", label = "Enable Drag" },
                { type = "float", cvar = "traj_drag_multiplier", label = "Drag Multiplier", min = 0.0, max = 5.0, decimals = 2 },
                { type = "float", cvar = "traj_drag_water_multiplier", label = "Water Drag Multiplier", min = 1.0, max = 10.0, decimals = 1 },
                { type = "header", label = "Gravity" },
                { type = "bool", cvar = "traj_gravity_enabled", label = "Enable Gravity" },
                { type = "float", cvar = "traj_gravity_multiplier", label = "Gravity Multiplier", min = 0.0, max = 5.0, decimals = 2 },
                { type = "float", cvar = "traj_gravity_water_multiplier", label = "Water Gravity Multiplier", min = 0.0, max = 200.0, decimals = 0 },
                { type = "header", label = "Wind" },
                { type = "bool", cvar = "traj_wind_enabled", label = "Enable Wind" },
                { type = "float", cvar = "traj_wind_strength", label = "Wind Strength (u/s)", min = 0.0, max = 100.0, decimals = 1 },
                { type = "float", cvar = "traj_wind_strength_min_variance", label = "Min Variance Multiplier", min = 0.0, max = 2.0, decimals = 2 },
                { type = "float", cvar = "traj_wind_strength_max_variance", label = "Max Variance Multiplier", min = 0.0, max = 2.0, decimals = 2 },
                { type = "float", cvar = "traj_wind_min_update_interval", label = "Min Update Interval (s)", min = 5.0, max = 300.0, decimals = 0 },
                { type = "float", cvar = "traj_wind_max_update_interval", label = "Max Update Interval (s)", min = 5.0, max = 300.0, decimals = 0 },
                { type = "float", cvar = "traj_wind_jitter_amount", label = "Turbulence Amount", min = 0.0, max = 2.0, decimals = 2 },
                { type = "header", label = "Wind Gusts" },
                { type = "float", cvar = "traj_wind_gust_chance", label = "Gust Chance", min = 0.0, max = 1.0, decimals = 2 },
                { type = "float", cvar = "traj_wind_gust_min_strength", label = "Gust Min Strength", min = 1.0, max = 5.0, decimals = 1 },
                { type = "float", cvar = "traj_wind_gust_max_strength", label = "Gust Max Strength", min = 1.0, max = 5.0, decimals = 1 },
                { type = "float", cvar = "traj_wind_gust_min_duration", label = "Gust Min Duration (s)", min = 0.5, max = 30.0, decimals = 1 },
                { type = "float", cvar = "traj_wind_gust_max_duration", label = "Gust Max Duration (s)", min = 0.5, max = 30.0, decimals = 1 },
            }
        },
        {
            name = "Surface Properties",
            icon = "icon16/bricks.png",
            custom_draw = function(parent)
                if not SURFACE_PROPS_PENETRATION then
                    local label = vgui.Create("DLabel", parent);
                    label:SetText("Error: SURFACE_PROPS_PENETRATION table not found.");
                    label:SetTextColor(Color(255, 100, 100));
                    label:Dock(TOP);
                    label:DockMargin(10,10,10,10);
                    return;
                end
                
                local search_panel = vgui.Create("DPanel", parent)
                search_panel:Dock(TOP)
                search_panel:SetTall(40)
                search_panel:DockMargin(0,0,0,5)
                search_panel.Paint = function(s, w, h)
                    draw.RoundedBox(0, 0, 0, w, h, THEME.bg_lighter);
                    draw.RoundedBox(0, 0, h-1, w, 1, THEME.divider);
                end

                local search = vgui.Create("DTextEntry", search_panel);
                search:Dock(FILL);
                search:DockMargin(10, 8, 10, 8);
                search:SetPlaceholderText("Search surface properties...");
                search:SetFont("DermaDefault")
                search.Paint = function(s, w, h)
                    draw.RoundedBox(4, 0, 0, w, h, Color(20, 20, 20, 200));
                    s:DrawTextEntryText(THEME.text, THEME.accent, THEME.text);

                    if (s:GetValue() == "" and s:GetPlaceholderText()) then
                        draw.SimpleText(
                            s:GetPlaceholderText(), 
                            s:GetFont(), 
                            5,
                            h / 2,
                            THEME.text_dim,
                            TEXT_ALIGN_LEFT, 
                            TEXT_ALIGN_CENTER
                        );
                    end
                end
                
                local scroll = vgui.Create("DScrollPanel", parent);
                scroll:Dock(FILL);
                scroll:DockMargin(0, 0, 0, 0);
                
                local list_layout = vgui.Create("DListLayout", scroll);
                list_layout:Dock(FILL);

                local sorted_keys = {};
                for k, v in pairs(SURFACE_PROPS_PENETRATION) do
                    table.insert(sorted_keys, k);
                end
                table.sort(sorted_keys);
                
                local function populate_list(filter)
                    list_layout:Clear();
                    
                    for idx, key in ipairs(sorted_keys) do
                        if filter and filter ~= "" and not string.find(string.lower(key), string.lower(filter), 1, true) then
                            continue;
                        end
                        
                        local panel = list_layout:Add("DPanel");
                        panel:SetTall(35);
                        panel:DockPadding(10, 0, 10, 0);
                        panel:DockMargin(5, 0, 5, 2);
                        panel.Paint = function(s, w, h)
                            draw.RoundedBox(4, 0, 0, w, h, THEME.bg_lighter);
                        end
                        
                        local label = vgui.Create("DLabel", panel);
                        label:SetText(key);
                        label:SetFont("DermaDefaultBold");
                        label:Dock(LEFT);
                        label:SetWide(180);
                        label:SetTextColor(THEME.text);
                        
                        local slider = vgui.Create("DNumSlider", panel);
                        slider:Dock(FILL);
                        slider:SetMin(0);
                        slider:SetMax(1.0);
                        slider:SetDecimals(2);
                        slider:SetValue(SURFACE_PROPS_PENETRATION[key]);
                        slider.Label:SetVisible(false);
                        slider.TextArea:SetTextColor(THEME.text);
                        
                        local function send_update()
                            net.Start("traj_surfaceprop_update");
                            net.WriteString(key);
                            net.WriteFloat(math.Round(slider:GetValue(), 2));
                            net.SendToServer();
                        end

                        slider.Think = function(s)
                            local isInteracting = s.Slider:GetDragging() or s.TextArea:IsEditing();
                            if isInteracting then
                                s.HasChanged = true;
                            elseif s.HasChanged then
                                s.HasChanged = false;
                                send_update();
                            end
                        end

                        slider.TextArea.OnEnter = function()
                            send_update();
                            slider.HasChanged = false;
                        end
                    end
                end
                
                populate_list();
                
                search.OnChange = function(s)
                    populate_list(s:GetValue());
                end
            end
        },
        {
            name = "Weapons",
            icon = "icon16/gun.png",
            lazy_load = true,
            custom_draw = function(parent)
                if not CONFIG_TYPES or not HL2_WEAPON_CLASSES then
                    local label = vgui.Create("DLabel", parent);
                    label:SetText("Error: Weapon configuration tables (CONFIG_TYPES/HL2_WEAPON_CLASSES) not found.");
                    label:SetTextColor(Color(255, 100, 100));
                    label:Dock(TOP);
                    label:DockMargin(10,10,10,10);
                    label:SizeToContents();
                    return;
                end

                local weapon_list = weapons.GetList();
                local sorted_weapons = {};
                local seen = {};
                
                for idx = 1, #weapon_list do
                    local wep = weapon_list[idx];
                    if not seen[wep.ClassName] then
                        table.insert(sorted_weapons, wep.ClassName);
                        seen[wep.ClassName] = true;
                    end
                end
                for idx = 1, #HL2_WEAPON_CLASSES do
                    local class_name = HL2_WEAPON_CLASSES[idx];
                    if not seen[class_name] then
                        table.insert(sorted_weapons, class_name);
                        seen[class_name] = true;
                    end
                end
                table.sort(sorted_weapons);

                local selected_source = nil;
                local selected_dest = nil;
                local mode_by_ammo = false;
                local selected_ammo = nil;

                local mode_toggle = vgui.Create("DPanel", parent);
                mode_toggle:Dock(TOP);
                mode_toggle:SetTall(35);
                mode_toggle:DockMargin(0, 0, 0, 5);
                mode_toggle.Paint = function(s, w, h)
                    draw.RoundedBox(4, 0, 0, w, h, THEME.bg_lighter);
                end

                local btn_individual = vgui.Create("DButton", mode_toggle);
                btn_individual:Dock(LEFT);
                btn_individual:SetText("Individual Weapons");
                btn_individual:SetTextColor(THEME.text);
                btn_individual:DockMargin(5, 5, 2, 5);
                btn_individual.Paint = function(s, w, h)
                    local col = not mode_by_ammo and THEME.accent or Color(60, 60, 60);
                    if s:IsHovered() and mode_by_ammo then
                        col = Color(80, 80, 80);
                    end
                    draw.RoundedBox(4, 0, 0, w, h, col);
                end
                btn_individual.PerformLayout = function(s, w, h)
                    s:SetWide(mode_toggle:GetWide() / 2 - 6);
                end

                local btn_ammo_type = vgui.Create("DButton", mode_toggle);
                btn_ammo_type:Dock(FILL);
                btn_ammo_type:SetText("By Ammo Type");
                btn_ammo_type:SetTextColor(THEME.text);
                btn_ammo_type:DockMargin(2, 5, 5, 5);
                btn_ammo_type.Paint = function(s, w, h)
                    local col = mode_by_ammo and THEME.accent or Color(60, 60, 60);
                    if s:IsHovered() and not mode_by_ammo then
                        col = Color(80, 80, 80);
                    end
                    draw.RoundedBox(4, 0, 0, w, h, col);
                end

                local HL2_WEAPON_AMMO_MAP = {
                    ["weapon_pistol"] = "Pistol",
                    ["weapon_357"] = "357",
                    ["weapon_shotgun"] = "Buckshot",
                    ["weapon_smg1"] = "SMG1",
                    ["weapon_ar2"] = "AR2",
                    ["weapon_alyxgun"] = "AlyxGun",
                    ["weapon_annabelle"] = "Buckshot",
                    ["npc_turret_floor"] = "AR2",
                    ["npc_turret_ceiling"] = "Pistol",
                    ["npc_turret_ground"] = "AR2",
                    ["prop_vehicle_airboat"] = "AirboatGun",
                    ["func_tank"] = "AR2",
                    ["gmod_turret"] = "Pistol",
                };

                local function get_weapons_by_ammo()
                    local ammo_map = {};
                    for idx = 1, #sorted_weapons do
                        local class_name = sorted_weapons[idx];
                        if not (WEAPON_BLACKLIST and WEAPON_BLACKLIST[class_name]) then
                            local ammo = nil;
                            
                            if HL2_WEAPON_AMMO_MAP[class_name] then
                                ammo = HL2_WEAPON_AMMO_MAP[class_name];
                            else
                                local wep_table = weapons.Get(class_name);
                                if wep_table and wep_table.Primary and wep_table.Primary.Ammo then
                                    ammo = wep_table.Primary.Ammo;
                                end
                            end
                            
                            if ammo and ammo ~= "" and ammo ~= "none" then
                                ammo_map[ammo] = ammo_map[ammo] or {};
                                table.insert(ammo_map[ammo], class_name);
                            end
                        end
                    end
                    return ammo_map;
                end

                local search_bar = vgui.Create("DPanel", parent);
                search_bar:Dock(TOP);
                search_bar:SetTall(40);
                search_bar:DockMargin(0, 0, 0, 5);
                search_bar.Paint = function(s, w, h)
                    draw.RoundedBox(0, 0, 0, w, h, THEME.bg_lighter);
                    draw.RoundedBox(0, 0, h-1, w, 1, THEME.divider);
                end

                local search_left_container = vgui.Create("DPanel", search_bar);
                search_left_container:Dock(LEFT);
                search_left_container.Paint = function() end
                search_left_container.PerformLayout = function(s, w, h)
                    s:SetWide(search_bar:GetWide() / 2 - 6);
                end

                local search_left = vgui.Create("DTextEntry", search_left_container);
                search_left:Dock(FILL);
                search_left:DockMargin(8, 8, 4, 8);
                search_left:SetPlaceholderText("Search Source Weapon...");
                search_left.Paint = function(s, w, h)
                    draw.RoundedBox(4, 0, 0, w, h, Color(20, 20, 20, 200));
                    s:DrawTextEntryText(THEME.text, THEME.accent, THEME.text);
                    if s:GetValue() == "" and s:GetPlaceholderText() then
                        draw.SimpleText(s:GetPlaceholderText(), s:GetFont(), 5, h / 2, THEME.text_dim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER);
                    end
                end

                local search_right_container = vgui.Create("DPanel", search_bar);
                search_right_container:Dock(FILL);
                search_right_container.Paint = function() end

                local search_right = vgui.Create("DTextEntry", search_right_container);
                search_right:Dock(FILL);
                search_right:DockMargin(4, 8, 8, 8);
                search_right:SetPlaceholderText("Search Destination Weapon...");
                search_right.Paint = function(s, w, h)
                    draw.RoundedBox(4, 0, 0, w, h, Color(20, 20, 20, 200));
                    s:DrawTextEntryText(THEME.text, THEME.accent, THEME.text);
                    if s:GetValue() == "" and s:GetPlaceholderText() then
                        draw.SimpleText(s:GetPlaceholderText(), s:GetFont(), 5, h / 2, THEME.text_dim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER);
                    end
                end

                local search_ammo = vgui.Create("DTextEntry", search_right_container);
                search_ammo:Dock(FILL);
                search_ammo:DockMargin(4, 8, 8, 8);
                search_ammo:SetPlaceholderText("Search Ammo Type...");
                search_ammo:SetVisible(false);
                search_ammo.Paint = function(s, w, h)
                    draw.RoundedBox(4, 0, 0, w, h, Color(20, 20, 20, 200));
                    s:DrawTextEntryText(THEME.text, THEME.accent, THEME.text);
                    if s:GetValue() == "" and s:GetPlaceholderText() then
                        draw.SimpleText(s:GetPlaceholderText(), s:GetFont(), 5, h / 2, THEME.text_dim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER);
                    end
                end

                local lists_container = vgui.Create("DPanel", parent);
                lists_container:Dock(TOP);
                lists_container:SetTall(210);
                lists_container:DockMargin(0, 0, 0, 5);
                lists_container.Paint = function(s, w, h) end

                local left_panel = vgui.Create("DPanel", lists_container);
                left_panel:Dock(LEFT);
                left_panel:DockMargin(0, 0, 2, 0);
                left_panel.Paint = function(s, w, h)
                    draw.RoundedBox(4, 0, 0, w, h, THEME.bg_lighter);
                end
                left_panel.PerformLayout = function(s, w, h)
                    s:SetWide(lists_container:GetWide() / 2 - 3);
                end

                local left_header = vgui.Create("DPanel", left_panel);
                left_header:Dock(TOP);
                left_header:SetTall(30);
                left_header.header_text = "SOURCE (Copy From)";
                left_header.Paint = function(s, w, h)
                    draw.RoundedBoxEx(4, 0, 0, w, h, THEME.bg_dark, true, true, false, false);
                    draw.SimpleText(s.header_text, "DermaDefaultBold", w/2, h/2, THEME.accent, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER);
                end

                local left_scroll = vgui.Create("DScrollPanel", left_panel);
                left_scroll:Dock(FILL);
                left_scroll:DockMargin(5, 5, 5, 5);

                local right_panel = vgui.Create("DPanel", lists_container);
                right_panel:Dock(FILL);
                right_panel:DockMargin(2, 0, 0, 0);
                right_panel.Paint = function(s, w, h)
                    draw.RoundedBox(4, 0, 0, w, h, THEME.bg_lighter);
                end

                local right_header = vgui.Create("DPanel", right_panel);
                right_header:Dock(TOP);
                right_header:SetTall(30);
                right_header.header_text = "DESTINATION (Configure)";
                right_header.Paint = function(s, w, h)
                    draw.RoundedBoxEx(4, 0, 0, w, h, THEME.bg_dark, true, true, false, false);
                    draw.SimpleText(s.header_text, "DermaDefaultBold", w/2, h/2, THEME.accent, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER);
                end

                local right_scroll = vgui.Create("DScrollPanel", right_panel);
                right_scroll:Dock(FILL);
                right_scroll:DockMargin(5, 5, 5, 5);

                local config_panel = vgui.Create("DPanel", parent);
                config_panel:Dock(FILL);
                config_panel:DockMargin(0, 0, 0, 0);
                config_panel.Paint = function(s, w, h)
                    draw.RoundedBox(4, 0, 0, w, h, THEME.bg_lighter);
                end

                local config_scroll = vgui.Create("DScrollPanel", config_panel);
                config_scroll:Dock(FILL);
                config_scroll:DockMargin(10, 10, 10, 10);

                local ammo_list_panel = vgui.Create("DPanel", lists_container);
                ammo_list_panel:Dock(FILL);
                ammo_list_panel:SetVisible(false);
                ammo_list_panel.Paint = function(s, w, h)
                    draw.RoundedBox(4, 0, 0, w, h, THEME.bg_lighter);
                end

                local ammo_header = vgui.Create("DPanel", ammo_list_panel);
                ammo_header:Dock(TOP);
                ammo_header:SetTall(30);
                ammo_header.header_text = "AMMO TYPES (Select to Configure)";
                ammo_header.Paint = function(s, w, h)
                    draw.RoundedBoxEx(4, 0, 0, w, h, THEME.bg_dark, true, true, false, false);
                    draw.SimpleText(s.header_text, "DermaDefaultBold", w/2, h/2, THEME.accent, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER);
                end

                local ammo_scroll = vgui.Create("DScrollPanel", ammo_list_panel);
                ammo_scroll:Dock(FILL);
                ammo_scroll:DockMargin(5, 5, 5, 5);

                local function create_weapon_button(parent_scroll, class_name, is_source)
                    local btn = vgui.Create("DButton", parent_scroll);
                    btn:Dock(TOP);
                    btn:SetTall(25);
                    btn:SetText("");
                    btn:DockMargin(0, 0, 0, 2);
                    
                    btn.Paint = function(s, w, h)
                        local is_selected = is_source and (selected_source == class_name) or (not is_source and selected_dest == class_name);
                        local bg_col = Color(35, 35, 35);
                        
                        if is_selected then
                            bg_col = THEME.accent;
                        elseif s:IsHovered() then
                            bg_col = Color(50, 50, 50);
                        end
                        
                        draw.RoundedBox(4, 0, 0, w, h, bg_col);
                        
                        local text_col = is_selected and Color(255, 255, 255) or THEME.text;
                        draw.SimpleText(class_name, "DermaDefault", 10, h/2, text_col, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER);
                        
                        if is_selected then
                            draw.SimpleText(is_source and "◀" or "●", "DermaDefaultBold", w - 10, h/2, Color(255,255,255), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER);
                        end
                    end
                    
                    return btn;
                end

                local function create_ammo_button(parent_scroll, ammo_name, weapon_count)
                    local btn = vgui.Create("DButton", parent_scroll);
                    btn:Dock(TOP);
                    btn:SetTall(30);
                    btn:SetText("");
                    btn:DockMargin(0, 0, 0, 2);
                    
                    btn.Paint = function(s, w, h)
                        local is_selected = selected_ammo == ammo_name;
                        local bg_col = Color(35, 35, 35);
                        
                        if is_selected then
                            bg_col = THEME.accent;
                        elseif s:IsHovered() then
                            bg_col = Color(50, 50, 50);
                        end
                        
                        draw.RoundedBox(4, 0, 0, w, h, bg_col);
                        
                        local text_col = is_selected and Color(255, 255, 255) or THEME.text;
                        draw.SimpleText(ammo_name, "DermaDefault", 10, h/2 - 5, text_col, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER);
                        draw.SimpleText(weapon_count .. " weapon" .. (weapon_count == 1 and "" or "s"), "DermaDefault", 10, h/2 + 7, Color(150, 150, 150), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER);
                        
                        if is_selected then
                            draw.SimpleText("●", "DermaDefaultBold", w - 10, h/2, Color(255,255,255), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER);
                        end
                    end
                    
                    return btn;
                end

                local function rebuild_config_panel(class_name, is_ammo_mode, ammo_weapons)
                    config_scroll:Clear();
                    
                    if not class_name and not is_ammo_mode then
                        local no_sel = vgui.Create("DLabel", config_scroll);
                        no_sel:SetText("Select a destination weapon to configure");
                        no_sel:SetTextColor(THEME.text_dim);
                        no_sel:Dock(TOP);
                        no_sel:DockMargin(10, 10, 10, 10);
                        no_sel:SetFont("DermaDefaultBold");
                        return;
                    end

                    if is_ammo_mode and not selected_ammo then
                        local no_sel = vgui.Create("DLabel", config_scroll);
                        no_sel:SetText("Select an ammo type to configure");
                        no_sel:SetTextColor(THEME.text_dim);
                        no_sel:Dock(TOP);
                        no_sel:DockMargin(10, 10, 10, 10);
                        no_sel:SetFont("DermaDefaultBold");
                        return;
                    end

                    if is_ammo_mode and ammo_weapons then
                        local info_panel = vgui.Create("DPanel", config_scroll);
                        info_panel:Dock(TOP);
                        info_panel:SetTall(60);
                        info_panel:DockMargin(0, 0, 0, 10);
                        info_panel.Paint = function(s, w, h)
                            draw.RoundedBox(4, 0, 0, w, h, Color(40, 40, 60));
                            draw.SimpleText("Ammo Type: " .. selected_ammo, "DermaDefaultBold", 10, 15, THEME.accent, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER);
                            draw.SimpleText("Weapons: " .. #ammo_weapons, "DermaDefault", 10, 35, THEME.text, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER);
                        end

                        local weapons_label = vgui.Create("DLabel", config_scroll);
                        weapons_label:SetText("Weapons using " .. selected_ammo .. ": " .. table.concat(ammo_weapons, ", "));
                        weapons_label:SetTextColor(THEME.text_dim);
                        weapons_label:SetWrap(true);
                        weapons_label:SetAutoStretchVertical(true);
                        weapons_label:Dock(TOP);
                        weapons_label:DockMargin(0, 0, 0, 10);

                        local div = vgui.Create("DPanel", config_scroll);
                        div:SetTall(2);
                        div:Dock(TOP);
                        div:DockMargin(0, 0, 0, 10);
                        div.Paint = function(s, w, h) draw.RoundedBox(0, 0, 0, w, h, THEME.divider) end
                    end

                    local function create_slider_row(label_text, cfg_type, default_val, min_val, max_val, decimals)
                        local panel = vgui.Create("DPanel", config_scroll);
                        panel:Dock(TOP);
                        panel:SetTall(30);
                        panel:DockMargin(0, 0, 0, 2);
                        panel.Paint = function(s, w, h) end
                        
                        local current_table = CONFIG_TYPES[cfg_type];
                        local is_using_default = false;
                        local default_source = "";
                        local actual_value;

                        if is_ammo_mode then
                            local def = current_table and current_table["default"];
                            if def and type(def) == "number" then
                                actual_value = def;
                            else
                                actual_value = default_val;
                            end
                            is_using_default = true;
                            default_source = "batch mode (shows default)";
                        else
                            local current_val = current_table and current_table[class_name];
                            if current_val and type(current_val) == "number" then
                                actual_value = current_val;
                            else
                                local def = current_table and current_table["default"];
                                if def and type(def) == "number" then
                                    actual_value = def;
                                    is_using_default = true;
                                    default_source = "global default";
                                else
                                    actual_value = default_val;
                                    is_using_default = true;
                                    default_source = "fallback default";
                                end
                            end
                        end
                        
                        local label = vgui.Create("DLabel", panel);
                        label:SetText(label_text);
                        label:Dock(LEFT);
                        label:SetWide(140);
                        label:SetTextColor(THEME.text_dim);
                        if is_using_default then
                            label:SetTooltip(label_text .. " (using " .. default_source .. ": " .. actual_value .. ")");
                        end
                    
                        if is_using_default then
                            local indicator = vgui.Create("DPanel", panel);
                            indicator:Dock(LEFT);
                            indicator:SetWide(4);
                            indicator:DockMargin(0, 6, 4, 6);
                            indicator.Paint = function(s, w, h)
                                draw.RoundedBox(1, 0, 0, w, h, Color(255, 180, 0));
                            end
                            indicator:SetTooltip("Using " .. default_source);
                        end
                    
                        local btn_copy = vgui.Create("DButton", panel);
                        btn_copy:SetText("Copy");
                        btn_copy:Dock(RIGHT);
                        btn_copy:SetWide(45);
                        btn_copy:DockMargin(5, 2, 0, 2);
                        btn_copy:SetTextColor(THEME.text);
                        btn_copy.Paint = function(s, w, h)
                            local enabled = is_ammo_mode and selected_source or (selected_source and selected_source ~= class_name);
                            local col = Color(60, 60, 60);
                            if not enabled then
                                col = Color(40, 40, 40);
                            elseif s:IsHovered() then
                                col = Color(80, 80, 80);
                            end
                            draw.RoundedBox(4, 0, 0, w, h, col);
                        end
                        btn_copy.DoClick = function()
                            if not selected_source then
                                LocalPlayer():ChatPrint("Select a source weapon on the left first.");
                                return;
                            end
                            if is_ammo_mode then
                                if not ammo_weapons or #ammo_weapons == 0 then
                                    LocalPlayer():ChatPrint("No weapons found for this ammo type.");
                                    return;
                                end
                                for _, wep_class in ipairs(ammo_weapons) do
                                    RunConsoleCommand("traj_weapon_config_copy_single", cfg_type, selected_source, wep_class);
                                end
                                LocalPlayer():ChatPrint("Copied " .. label_text .. " from " .. selected_source .. " to " .. #ammo_weapons .. " weapons");
                            else
                                if selected_source == class_name then
                                    LocalPlayer():ChatPrint("Cannot copy from itself.");
                                    return;
                                end
                                RunConsoleCommand("traj_weapon_config_copy_single", cfg_type, selected_source, class_name);
                                LocalPlayer():ChatPrint("Copied " .. label_text .. " from " .. selected_source);
                                timer.Simple(0.1, function()
                                    if IsValid(config_scroll) then
                                        rebuild_config_panel(class_name);
                                    end
                                end);
                            end
                        end
                        btn_copy:SetTooltip(is_ammo_mode and ("Copy " .. label_text .. " to all " .. selected_ammo .. " weapons") or ("Copy " .. label_text .. " from source weapon"));
                    
                        local btn_reset = vgui.Create("DButton", panel);
                        btn_reset:SetText("Reset");
                        btn_reset:Dock(RIGHT);
                        btn_reset:SetWide(45);
                        btn_reset:DockMargin(5, 2, 0, 2);
                        btn_reset:SetTextColor(THEME.text);
                        btn_reset.Paint = function(s, w, h)
                            draw.RoundedBox(4, 0, 0, w, h, s:IsHovered() and Color(80, 80, 80) or Color(60, 60, 60))
                        end
                        btn_reset.DoClick = function()
                            if is_ammo_mode then
                                if not ammo_weapons or #ammo_weapons == 0 then
                                    LocalPlayer():ChatPrint("No weapons found for this ammo type.");
                                    return;
                                end
                                for _, wep_class in ipairs(ammo_weapons) do
                                    RunConsoleCommand("traj_weapon_config_reset_single", cfg_type, wep_class);
                                end
                                LocalPlayer():ChatPrint("Reset " .. label_text .. " to default for " .. #ammo_weapons .. " weapons");
                            else
                                RunConsoleCommand("traj_weapon_config_reset_single", cfg_type, class_name);
                                LocalPlayer():ChatPrint("Reset " .. label_text .. " to default");
                                timer.Simple(0.1, function()
                                    if IsValid(config_scroll) then
                                        rebuild_config_panel(class_name);
                                    end
                                end);
                            end
                        end
                        btn_reset:SetTooltip(is_ammo_mode and ("Reset " .. label_text .. " to default for all " .. selected_ammo .. " weapons") or ("Reset " .. label_text .. " to default"));
                    
                        local slider = vgui.Create("DNumSlider", panel);
                        slider:Dock(FILL);
                        slider:SetMin(min_val);
                        slider:SetMax(max_val);
                        slider:SetDecimals(decimals);
                        slider.Label:SetVisible(false);
                        slider.TextArea:SetTextColor(THEME.text);
                        slider:SetValue(actual_value);
                        
                        if is_using_default then
                            slider:SetTooltip("Using " .. default_source .. ": " .. actual_value);
                        end
                    
                        local function send_update()
                            if is_ammo_mode then
                                if not ammo_weapons or #ammo_weapons == 0 then return; end
                                for _, wep_class in ipairs(ammo_weapons) do
                                    net.Start("traj_weapon_config_update");
                                    net.WriteString(cfg_type);
                                    net.WriteString(wep_class);
                                    net.WriteBool(false);
                                    net.WriteFloat(math.Round(slider:GetValue(), decimals));
                                    net.SendToServer();
                                end
                            else
                                net.Start("traj_weapon_config_update");
                                net.WriteString(cfg_type);
                                net.WriteString(class_name);
                                net.WriteBool(false);
                                net.WriteFloat(math.Round(slider:GetValue(), decimals));
                                net.SendToServer();
                                timer.Simple(0.1, function()
                                    if IsValid(config_scroll) then
                                        rebuild_config_panel(class_name);
                                    end
                                end);
                            end
                        end
                    
                        slider.Think = function(s)
                            local isInteracting = s.Slider:GetDragging() or s.TextArea:IsEditing();
                            if isInteracting then
                                s.HasChanged = true;
                            elseif s.HasChanged then
                                s.HasChanged = false;
                                send_update();
                            end
                        end
                    
                        slider.TextArea.OnEnter = function()
                            send_update();
                            slider.HasChanged = false;
                        end
                    end

                    local function create_checkbox_row(label_text, cfg_type, default_val)
                        local panel = vgui.Create("DPanel", config_scroll);
                        panel:Dock(TOP);
                        panel:SetTall(30);
                        panel:DockMargin(0, 0, 0, 2);
                        panel.Paint = function(s, w, h) end
                        
                        local current_table = CONFIG_TYPES[cfg_type];
                        local is_using_default = false;
                        local default_source = "";
                        local actual_value;

                        if is_ammo_mode then
                            local def = current_table and current_table["default"];
                            if def ~= nil and type(def) == "boolean" then
                                actual_value = def;
                            else
                                actual_value = default_val;
                            end

                            is_using_default = true;
                            default_source = "batch mode (shows default)";
                        else
                            local current_val = current_table and current_table[class_name];
                            if current_val ~= nil and type(current_val) == "boolean" then
                                actual_value = current_val;
                            else
                                local def = current_table and current_table["default"];
                                if def ~= nil and type(def) == "boolean" then
                                    actual_value = def;
                                    is_using_default = true;
                                    default_source = "global default";
                                else
                                    actual_value = default_val;
                                    is_using_default = true;
                                    default_source = "fallback default";
                                end
                            end
                        end
                        
                        local label = vgui.Create("DLabel", panel);
                        label:SetText(label_text);
                        label:Dock(LEFT);
                        label:SetWide(140);
                        label:SetTextColor(THEME.text_dim);
                        if is_using_default then
                            label:SetTooltip(label_text .. " (using " .. default_source .. ": " .. tostring(actual_value) .. ")");
                        end
                    
                        if is_using_default then
                            local indicator = vgui.Create("DPanel", panel);
                            indicator:Dock(LEFT);
                            indicator:SetWide(4);
                            indicator:DockMargin(0, 6, 4, 6);
                            indicator.Paint = function(s, w, h)
                                draw.RoundedBox(1, 0, 0, w, h, Color(255, 180, 0));
                            end

                            indicator:SetTooltip("Using " .. default_source);
                        end
                    
                        local btn_copy = vgui.Create("DButton", panel);
                        btn_copy:SetText("Copy");
                        btn_copy:Dock(RIGHT);
                        btn_copy:SetWide(45);
                        btn_copy:DockMargin(5, 2, 0, 2);
                        btn_copy:SetTextColor(THEME.text);
                        btn_copy.Paint = function(s, w, h)
                            local enabled = is_ammo_mode and selected_source or (selected_source and selected_source ~= class_name);
                            local col = Color(60, 60, 60);
                            if not enabled then
                                col = Color(40, 40, 40);
                            elseif s:IsHovered() then
                                col = Color(80, 80, 80);
                            end

                            draw.RoundedBox(4, 0, 0, w, h, col);
                        end

                        btn_copy.DoClick = function()
                            if not selected_source then
                                LocalPlayer():ChatPrint("Select a source weapon on the left first.");
                                return;
                            end

                            if is_ammo_mode then
                                if not ammo_weapons or #ammo_weapons == 0 then
                                    LocalPlayer():ChatPrint("No weapons found for this ammo type.");
                                    return;
                                end

                                for _, wep_class in ipairs(ammo_weapons) do
                                    RunConsoleCommand("traj_weapon_config_copy_single", cfg_type, selected_source, wep_class);
                                end

                                LocalPlayer():ChatPrint("Copied " .. label_text .. " from " .. selected_source .. " to " .. #ammo_weapons .. " weapons");
                            else
                                if selected_source == class_name then
                                    LocalPlayer():ChatPrint("Cannot copy from itself.");
                                    return;
                                end

                                RunConsoleCommand("traj_weapon_config_copy_single", cfg_type, selected_source, class_name);
                                LocalPlayer():ChatPrint("Copied " .. label_text .. " from " .. selected_source);
                                timer.Simple(0.1, function()
                                    if IsValid(config_scroll) then
                                        rebuild_config_panel(class_name);
                                    end
                                end);
                            end
                        end

                        btn_copy:SetTooltip(is_ammo_mode and ("Copy " .. label_text .. " to all " .. selected_ammo .. " weapons") or ("Copy " .. label_text .. " from source weapon"));
                    
                        local btn_reset = vgui.Create("DButton", panel);
                        btn_reset:SetText("Reset");
                        btn_reset:Dock(RIGHT);
                        btn_reset:SetWide(45);
                        btn_reset:DockMargin(5, 2, 0, 2);
                        btn_reset:SetTextColor(THEME.text);
                        btn_reset.Paint = function(s, w, h)
                            draw.RoundedBox(4, 0, 0, w, h, s:IsHovered() and Color(80, 80, 80) or Color(60, 60, 60))
                        end

                        btn_reset.DoClick = function()
                            if is_ammo_mode then
                                if not ammo_weapons or #ammo_weapons == 0 then
                                    LocalPlayer():ChatPrint("No weapons found for this ammo type.");
                                    return;
                                end

                                for _, wep_class in ipairs(ammo_weapons) do
                                    RunConsoleCommand("traj_weapon_config_reset_single", cfg_type, wep_class);
                                end

                                LocalPlayer():ChatPrint("Reset " .. label_text .. " to default for " .. #ammo_weapons .. " weapons");
                            else
                                RunConsoleCommand("traj_weapon_config_reset_single", cfg_type, class_name);
                                LocalPlayer():ChatPrint("Reset " .. label_text .. " to default");
                                timer.Simple(0.1, function()
                                    if IsValid(config_scroll) then
                                        rebuild_config_panel(class_name);
                                    end
                                end);
                            end
                        end

                        btn_reset:SetTooltip(is_ammo_mode and ("Reset " .. label_text .. " to default for all " .. selected_ammo .. " weapons") or ("Reset " .. label_text .. " to default"));
                    
                        local checkbox = vgui.Create("DCheckBoxLabel", panel);
                        checkbox:Dock(FILL);
                        checkbox:SetText("");
                        checkbox:SetValue(actual_value);
                        checkbox:DockMargin(5, 0, 5, 0);
                        
                        if is_using_default then
                            checkbox:SetTooltip("Using " .. default_source .. ": " .. tostring(actual_value));
                        end
                    
                        checkbox.OnChange = function(s, val)
                            if is_ammo_mode then
                                if not ammo_weapons or #ammo_weapons == 0 then
                                    return;
                                end

                                for _, wep_class in ipairs(ammo_weapons) do
                                    net.Start("traj_weapon_config_update");
                                    net.WriteString(cfg_type);
                                    net.WriteString(wep_class);
                                    net.WriteBool(true);
                                    net.WriteBool(val);
                                    net.SendToServer();
                                end
                            else
                                net.Start("traj_weapon_config_update");
                                net.WriteString(cfg_type);
                                net.WriteString(class_name);
                                net.WriteBool(true);
                                net.WriteBool(val);
                                net.SendToServer();
                                timer.Simple(0.1, function()
                                    if IsValid(config_scroll) then
                                        rebuild_config_panel(class_name);
                                    end
                                end);
                            end
                        end
                    end

                        create_checkbox_row("Disabled/Blacklisted", "blacklist", false);

                    local div_blacklist = vgui.Create("DPanel", config_scroll);
                    div_blacklist:SetTall(2);
                    div_blacklist:Dock(TOP);
                    div_blacklist:DockMargin(0, 5, 0, 10);
                    div_blacklist.Paint = function(s, w, h) draw.RoundedBox(0, 0, 0, w, h, THEME.divider) end

                    create_slider_row("Speed (Units/s)", "speed", CONFIG_TYPES["speed"]["default"], 0, 50000, 0);
                    create_slider_row("Damage", "damage", CONFIG_TYPES["damage"]["default"], 0, 1000, 0);
                    create_slider_row("Penetration Power", "penetration_power", CONFIG_TYPES["penetration_power"]["default"], 0, 50, 2);
                    create_slider_row("Max Penetration Count", "penetration_count", CONFIG_TYPES["penetration_count"]["default"], 0, 50, 0);
                    create_slider_row("Drag Multiplier", "drag", CONFIG_TYPES["drag"]["default"], 0, 10, 3);
                    create_slider_row("Drop Multiplier", "drop", CONFIG_TYPES["drop"]["default"], 0, 10, 3);
                    create_slider_row("Min Speed (Units/s)", "min_speed", CONFIG_TYPES["min_speed"]["default"], 0, 50000, 0);
                    create_slider_row("Max Dist (Units)", "max_distance", CONFIG_TYPES["max_distance"]["default"], 0, 200000, 0);
                    create_slider_row("Spread Bias", "spread_bias", CONFIG_TYPES["spread_bias"]["default"], -1.0, 1.0, 2);
                    create_slider_row("Dropoff Start Distance (Units)", "dropoff_start", CONFIG_TYPES["dropoff_start"]["default"], 0, 200000, 0);
                    create_slider_row("Dropoff End Distance (Units)", "dropoff_end", CONFIG_TYPES["dropoff_end"]["default"], 0, 200000, 0);
                    create_slider_row("Dropoff Min Damage Multiplier", "dropoff_min_multiplier", CONFIG_TYPES["dropoff_min_multiplier"]["default"], 0.0, 1.0, 2);

                    local tracer_panel = vgui.Create("DPanel", config_scroll);
                    tracer_panel:Dock(TOP);
                    tracer_panel:SetTall(35);
                    tracer_panel:DockMargin(0, 5, 0, 5);
                    tracer_panel.Paint = function() end

                    local tracer_label = vgui.Create("DLabel", tracer_panel);
                    tracer_label:SetText("Tracer Colors");
                    tracer_label:Dock(LEFT);
                    tracer_label:SetWide(140);
                    tracer_label:SetTextColor(THEME.text_dim);

                    local current_tracer_colors = CONFIG_TYPES["tracer_colors"][is_ammo_mode and "default" or class_name] or CONFIG_TYPES["tracer_colors"]["default"];

                    local tracer_btn = vgui.Create("DButton", tracer_panel);
                    tracer_btn:SetText("Edit Colors");
                    tracer_btn:Dock(FILL);
                    tracer_btn:DockMargin(0, 2, 0, 2);
                    tracer_btn:SetTextColor(THEME.text);
                    tracer_btn.Paint = function(s, w, h)
                        local col = Color(60, 60, 60);
                        if s:IsHovered() then
                            col = Color(80, 80, 80);
                        end

                        draw.RoundedBox(4, 0, 0, w, h, col);

                        local preview_w = 20;
                        local preview_h = h - 8;
                        local preview_x = w - preview_w * 2 - 15;
                        local preview_y = 4;

                        draw.RoundedBox(2, preview_x, preview_y, preview_w, preview_h, current_tracer_colors[1]);
                        draw.RoundedBox(2, preview_x + preview_w + 5, preview_y, preview_w, preview_h, current_tracer_colors[2]);
                    end

                    tracer_btn.DoClick = function()
                        local popup = vgui.Create("DFrame");
                        popup:SetSize(480, 420);
                        popup:Center();
                        popup:SetTitle("Tracer Colors - " .. (is_ammo_mode and ("Ammo: " .. selected_ammo) or class_name));
                        popup:MakePopup();
                        popup:SetDeleteOnClose(true);
                        popup.Paint = function(s, w, h)
                            draw.RoundedBox(4, 0, 0, w, h, THEME.bg_dark);
                        end

                        local color1 = table.Copy(current_tracer_colors[1]);
                        local color2 = table.Copy(current_tracer_colors[2]);
                        
                        local current_flags = CONFIG_TYPES["tracer_flags"][is_ammo_mode and "default" or class_name] or 0;

                        local left_panel = vgui.Create("DPanel", popup);
                        left_panel:Dock(LEFT);
                        left_panel:SetWide(230);
                        left_panel:DockMargin(5, 30, 2, 5);
                        left_panel.Paint = function(s, w, h)
                            draw.RoundedBox(4, 0, 0, w, h, THEME.bg_lighter);
                        end

                        local label1 = vgui.Create("DLabel", left_panel);
                        label1:SetText("Core Color");
                        label1:SetTextColor(THEME.text);
                        label1:Dock(TOP);
                        label1:DockMargin(10, 5, 0, 0);
                        label1:SetFont("DermaDefaultBold");

                        local mixer1 = vgui.Create("DColorMixer", left_panel);
                        mixer1:Dock(FILL);
                        mixer1:DockMargin(10, 5, 10, 10);
                        mixer1:SetPalette(false);
                        mixer1:SetAlphaBar(true);
                        mixer1:SetWangs(true);
                        mixer1:SetColor(color1);

                        mixer1.ValueChanged = function(s, col)
                            color1 = col;
                        end

                        local right_panel = vgui.Create("DPanel", popup);
                        right_panel:Dock(FILL);
                        right_panel:DockMargin(2, 30, 5, 5);
                        right_panel.Paint = function(s, w, h)
                            draw.RoundedBox(4, 0, 0, w, h, THEME.bg_lighter);
                        end

                        local label2 = vgui.Create("DLabel", right_panel);
                        label2:SetText("Glow Color");
                        label2:SetTextColor(THEME.text);
                        label2:Dock(TOP);
                        label2:DockMargin(10, 5, 0, 0);
                        label2:SetFont("DermaDefaultBold");

                        local mixer2 = vgui.Create("DColorMixer", right_panel);
                        mixer2:Dock(FILL);
                        mixer2:DockMargin(10, 5, 10, 10);
                        mixer2:SetPalette(false);
                        mixer2:SetAlphaBar(true);
                        mixer2:SetWangs(true);
                        mixer2:SetColor(color2);

                        mixer2.ValueChanged = function(s, col)
                            color2 = col;
                        end

                        local flags_panel = vgui.Create("DPanel", popup);
                        flags_panel:Dock(BOTTOM);
                        flags_panel:SetTall(70);
                        flags_panel:DockMargin(5, 0, 5, 0);
                        flags_panel.Paint = function(s, w, h)
                            draw.RoundedBox(4, 0, 0, w, h, THEME.bg_lighter);
                        end

                        local flags_label = vgui.Create("DLabel", flags_panel);
                        flags_label:SetText("Tracer Options");
                        flags_label:Dock(TOP);
                        flags_label:DockMargin(10, 5, 0, 5);
                        flags_label:SetFont("DermaDefaultBold");
                        flags_label:SetTextColor(THEME.text);

                        local check_no_trail = vgui.Create("DCheckBoxLabel", flags_panel);
                        check_no_trail:SetText("No Tracer Trail (sprites only)");
                        check_no_trail:Dock(TOP);
                        check_no_trail:DockMargin(10, 0, 0, 0);
                        check_no_trail:SetTextColor(THEME.text);
                        check_no_trail:SetChecked(bit.band(current_flags, 0x1) ~= 0);

                        local check_disable_completely = vgui.Create("DCheckBoxLabel", flags_panel);
                        check_disable_completely:SetText("Disable Completely (no visuals)");
                        check_disable_completely:Dock(TOP);
                        check_disable_completely:DockMargin(10, 0, 0, 5);
                        check_disable_completely:SetTextColor(THEME.text);
                        check_disable_completely:SetChecked(bit.band(current_flags, 0x2) ~= 0);

                        check_no_trail.OnChange = function(s, val)
                            local flags = 0;
                            if val then flags = bit.bor(flags, 0x1); end
                            if check_disable_completely:GetChecked() then flags = bit.bor(flags, 0x2); end
                            current_flags = flags;
                        end

                        check_disable_completely.OnChange = function(s, val)
                            local flags = 0;
                            if check_no_trail:GetChecked() then flags = bit.bor(flags, 0x1); end
                            if val then flags = bit.bor(flags, 0x2); end
                            current_flags = flags;
                        end

                        local bottom_panel = vgui.Create("DPanel", popup);
                        bottom_panel:Dock(BOTTOM);
                        bottom_panel:SetTall(40);
                        bottom_panel:DockMargin(5, 5, 5, 5);
                        bottom_panel.Paint = function() end

                        local btn_save = vgui.Create("DButton", bottom_panel);
                        btn_save:SetText("Save");
                        btn_save:Dock(RIGHT);
                        btn_save:SetWide(100);
                        btn_save:DockMargin(5, 5, 0, 5);
                        btn_save:SetTextColor(Color(255, 255, 255));
                        btn_save.Paint = function(s, w, h)
                            local col = THEME.accent;
                            if s:IsHovered() then
                                col = Color(THEME.accent.r + 20, THEME.accent.g + 20, THEME.accent.b + 20);
                            end

                            draw.RoundedBox(4, 0, 0, w, h, col);
                        end

                        btn_save.DoClick = function()
                            if is_ammo_mode then
                                if not ammo_weapons or #ammo_weapons == 0 then
                                    LocalPlayer():ChatPrint("No weapons found for this ammo type.");
                                    return;
                                end

                                for _, wep_class in ipairs(ammo_weapons) do
                                    RunConsoleCommand("traj_weapon_config_set_tracer_colors", wep_class, 
                                        color1.r, color1.g, color1.b, color1.a,
                                        color2.r, color2.g, color2.b, color2.a);
                                    
                                    net.Start("traj_weapon_config_update");
                                    net.WriteString("tracer_flags");
                                    net.WriteString(wep_class);
                                    net.WriteBool(false);
                                    net.WriteFloat(current_flags);
                                    net.SendToServer();
                                end

                                LocalPlayer():ChatPrint("Set tracer colors for " .. #ammo_weapons .. " weapons");
                            else
                                RunConsoleCommand("traj_weapon_config_set_tracer_colors", class_name,
                                    color1.r, color1.g, color1.b, color1.a,
                                    color2.r, color2.g, color2.b, color2.a);
                                
                                net.Start("traj_weapon_config_update");
                                net.WriteString("tracer_flags");
                                net.WriteString(class_name);
                                net.WriteBool(false);
                                net.WriteFloat(current_flags);
                                net.SendToServer();

                                LocalPlayer():ChatPrint("Set tracer colors for " .. class_name);
                            end

                            current_tracer_colors[1] = Color(color1.r, color1.g, color1.b, color1.a);
                            current_tracer_colors[2] = Color(color2.r, color2.g, color2.b, color2.a);
                            
                            popup:Close();
                            
                            timer.Simple(0.1, function()
                                if IsValid(config_scroll) then
                                    rebuild_config_panel(class_name, is_ammo_mode, ammo_weapons);
                                end
                            end);
                        end

                        local btn_cancel = vgui.Create("DButton", bottom_panel);
                        btn_cancel:SetText("Cancel");
                        btn_cancel:Dock(RIGHT);
                        btn_cancel:SetWide(100);
                        btn_cancel:DockMargin(5, 5, 0, 5);
                        btn_cancel:SetTextColor(THEME.text);
                        btn_cancel.Paint = function(s, w, h)
                            local col = Color(60, 60, 60);
                            if s:IsHovered() then
                                col = Color(80, 80, 80);
                            end

                            draw.RoundedBox(4, 0, 0, w, h, col);
                        end

                        btn_cancel.DoClick = function()
                            popup:Close();
                        end
                    end

                    local div = vgui.Create("DPanel", config_scroll);
                    div:SetTall(2);
                    div:Dock(TOP);
                    div:DockMargin(0, 10, 0, 10);
                    div.Paint = function(s, w, h) draw.RoundedBox(0, 0, 0, w, h, THEME.divider) end

                    local buttons_panel = vgui.Create("DPanel", config_scroll);
                    buttons_panel:Dock(TOP);
                    buttons_panel:SetTall(30);
                    buttons_panel:DockMargin(0, 0, 0, 0);
                    buttons_panel.Paint = function() end

                    local btn_copy_all = vgui.Create("DButton", buttons_panel);
                    btn_copy_all:Dock(LEFT);
                    btn_copy_all.PerformLayout = function(s, w, h)
                        s:SetWide(buttons_panel:GetWide() / 2 - 3);
                    end
                    btn_copy_all:SetText(is_ammo_mode and "Copy All From Source To Ammo Type" or "Copy All From Source Weapon");
                    btn_copy_all:SetTextColor(THEME.text);
                    btn_copy_all:DockMargin(0, 0, 2, 0);
                    btn_copy_all.Paint = function(s, w, h)
                        local enabled = is_ammo_mode and selected_source or (selected_source and selected_source ~= class_name);
                        local col = Color(180, 120, 40);
                        if not enabled then
                            col = Color(60, 50, 30);
                        elseif s:IsHovered() then
                            col = Color(200, 140, 60);
                        end
                        draw.RoundedBox(4, 0, 0, w, h, col);
                    end
                    btn_copy_all.DoClick = function()
                        if not selected_source then
                            LocalPlayer():ChatPrint("Select a source weapon on the left first.");
                            return;
                        end
                        if is_ammo_mode then
                            if not ammo_weapons or #ammo_weapons == 0 then
                                LocalPlayer():ChatPrint("No weapons found for this ammo type.");
                                return;
                            end
                            for _, wep_class in ipairs(ammo_weapons) do
                                RunConsoleCommand("traj_weapon_config_copy_all", selected_source, wep_class);
                            end
                            LocalPlayer():ChatPrint("Copied all values from " .. selected_source .. " to " .. #ammo_weapons .. " weapons");
                        else
                            if selected_source == class_name then
                                LocalPlayer():ChatPrint("Cannot copy from itself.");
                                return;
                            end
                            RunConsoleCommand("traj_weapon_config_copy_all", selected_source, class_name);
                            LocalPlayer():ChatPrint("Copied all values from " .. selected_source);
                            timer.Simple(0.1, function()
                                if IsValid(config_scroll) then
                                    rebuild_config_panel(class_name);
                                end
                            end);
                        end
                    end

                    local btn_reset_all = vgui.Create("DButton", buttons_panel);
                    btn_reset_all:Dock(FILL);
                    btn_reset_all:SetText(is_ammo_mode and "Reset All Ammo Type Weapons" or "Reset All To Default");
                    btn_reset_all:SetTextColor(THEME.text);
                    btn_reset_all:DockMargin(2, 0, 0, 0);
                    btn_reset_all.Paint = function(s, w, h)
                        draw.RoundedBox(4, 0, 0, w, h, s:IsHovered() and Color(180, 60, 60) or Color(150, 40, 40))
                    end
                    btn_reset_all.DoClick = function()
                        if is_ammo_mode then
                            if not ammo_weapons or #ammo_weapons == 0 then
                                LocalPlayer():ChatPrint("No weapons found for this ammo type.");
                                return;
                            end
                            for _, wep_class in ipairs(ammo_weapons) do
                                RunConsoleCommand("traj_weapon_config_reset_single_all", wep_class);
                            end
                            LocalPlayer():ChatPrint("Reset all values to default for " .. #ammo_weapons .. " weapons");
                        else
                            RunConsoleCommand("traj_weapon_config_reset_single_all", class_name);
                            LocalPlayer():ChatPrint("Reset all values to default");
                            timer.Simple(0.1, function()
                                if IsValid(config_scroll) then
                                    rebuild_config_panel(class_name);
                                end
                            end);
                        end
                    end
                end

                local function populate_left(filter)
                    left_scroll:Clear();
                    for _, class_name in ipairs(sorted_weapons) do
                        if WEAPON_BLACKLIST and WEAPON_BLACKLIST[class_name] then continue; end
                        if filter and filter ~= "" and not string.find(string.lower(class_name), string.lower(filter), 1, true) then continue; end
                        
                        local btn = create_weapon_button(left_scroll, class_name, true);
                        btn.DoClick = function()
                            selected_source = class_name;
                            populate_left(search_left:GetValue());
                        end
                    end
                end

                local function populate_right(filter)
                    right_scroll:Clear();
                    for _, class_name in ipairs(sorted_weapons) do
                        if WEAPON_BLACKLIST and WEAPON_BLACKLIST[class_name] then continue; end
                        if filter and filter ~= "" and not string.find(string.lower(class_name), string.lower(filter), 1, true) then continue; end
                        
                        local btn = create_weapon_button(right_scroll, class_name, false);
                        btn.DoClick = function()
                            selected_dest = class_name;
                            populate_right(search_right:GetValue());
                            rebuild_config_panel(class_name);
                        end
                    end
                end

                local function populate_ammo(filter)
                    ammo_scroll:Clear();
                    local ammo_map = get_weapons_by_ammo();
                    local sorted_ammo = {};
                    for ammo_name, _ in pairs(ammo_map) do
                        table.insert(sorted_ammo, ammo_name);
                    end
                    table.sort(sorted_ammo);
                    
                    for _, ammo_name in ipairs(sorted_ammo) do
                        if filter and filter ~= "" and not string.find(string.lower(ammo_name), string.lower(filter), 1, true) then continue; end
                        
                        local weapons_in_ammo = ammo_map[ammo_name];
                        local btn = create_ammo_button(ammo_scroll, ammo_name, #weapons_in_ammo);
                        btn.DoClick = function()
                            selected_ammo = ammo_name;
                            populate_ammo(search_ammo:GetValue());
                            rebuild_config_panel(nil, true, weapons_in_ammo);
                        end
                    end
                end

                local function switch_mode(to_ammo_mode)
                    mode_by_ammo = to_ammo_mode;
                    
                    search_right:SetVisible(not to_ammo_mode);
                    search_ammo:SetVisible(to_ammo_mode);
                    
                    right_panel:SetVisible(not to_ammo_mode);
                    ammo_list_panel:SetVisible(to_ammo_mode);
                    
                    if to_ammo_mode then
                        ammo_header.header_text = "AMMO TYPES (Select to Configure)";
                        selected_ammo = nil;
                        populate_ammo();
                        rebuild_config_panel(nil, true, nil);
                    else
                        rebuild_config_panel(selected_dest);
                    end
                end

                populate_left();
                populate_right();
                rebuild_config_panel(nil);

                search_left.OnChange = function(s)
                    populate_left(s:GetValue());
                end

                search_right.OnChange = function(s)
                    populate_right(s:GetValue());
                end

                search_ammo.OnChange = function(s)
                    populate_ammo(s:GetValue());
                end

                btn_individual.DoClick = function()
                    if not mode_by_ammo then return; end
                    switch_mode(false);
                end

                btn_ammo_type.DoClick = function()
                    if mode_by_ammo then return; end
                    switch_mode(true);
                end
            end
        },
        {
            name = "Networking",
            icon = "icon16/server.png",
            vars = {
                { type = "header", label = "Networking" },
                { type = "bool", cvar = "traj_net_reliable", label = "Reliable projectiles" },
                { type = "dropdown", cvar = "traj_net_send_method", label = "Projectiles send method", options = { "PVS", "PAS", "Broadcast" } },
            }
        },
        {
            name = "Configs",
            icon = "icon16/package.png",
            lazy_load = true,
            custom_draw = function(parent)
                local backup_dir = "traj/backup";
                file.CreateDir(backup_dir);
                
                local info_bar = vgui.Create("DPanel", parent);
                info_bar:Dock(TOP);
                info_bar:SetTall(25);
                info_bar:DockMargin(0, 0, 0, 5);
                info_bar.Paint = function(s, w, h)
                    draw.RoundedBox(0, 0, 0, w, h, THEME.bg_lighter);
                    draw.RoundedBox(0, 0, h - 1, w, 1, THEME.divider);
                end
                
                local lbl_info = vgui.Create("DLabel", info_bar);
                lbl_info:SetText("Client backups saved to: garrysmod/data/traj/backup/  |  Server backups saved on server in same location");
                lbl_info:SetPos(10, 5);
                lbl_info:SetSize(600, 15);
                lbl_info:SetTextColor(THEME.text_dim);
                
                local top_bar = vgui.Create("DPanel", parent);
                top_bar:Dock(TOP);
                top_bar:SetTall(150);
                top_bar:DockMargin(0, 0, 0, 5);
                top_bar.Paint = function(s, w, h)
                    draw.RoundedBox(0, 0, 0, w, h, THEME.bg_lighter);
                    draw.RoundedBox(0, 0, h - 1, w, 1, THEME.divider);
                end
            
                local lbl_create = vgui.Create("DLabel", top_bar);
                lbl_create:SetText("Create New Backup");
                lbl_create:SetPos(10, 10);
                lbl_create:SetSize(200, 20);
                lbl_create:SetFont("DermaDefaultBold");
                lbl_create:SetTextColor(THEME.text);
            
                local lbl_name = vgui.Create("DLabel", top_bar);
                lbl_name:SetText("Backup Name:");
                lbl_name:SetPos(10, 35);
                lbl_name:SetSize(100, 20);
                lbl_name:SetTextColor(THEME.text);
            
                local entry_name = vgui.Create("DTextEntry", top_bar);
                entry_name:SetPos(110, 35);
                entry_name:SetSize(200, 25);
                entry_name:SetPlaceholderText("Enter backup name...");
                entry_name.Paint = function(s, w, h)
                    draw.RoundedBox(4, 0, 0, w, h, THEME.bg_dark);
                    s:DrawTextEntryText(THEME.text, THEME.accent, THEME.text);
                    if s:GetValue() == "" then
                        draw.SimpleText(s:GetPlaceholderText(), "DermaDefault", 5, h / 2, THEME.text_dim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER);
                    end
                end
            
                local lbl_include = vgui.Create("DLabel", top_bar);
                lbl_include:SetText("Include in backup:");
                lbl_include:SetPos(10, 70);
                lbl_include:SetSize(150, 20);
                lbl_include:SetTextColor(THEME.text);
            
                local check_surfaceprops = vgui.Create("DCheckBoxLabel", top_bar);
                check_surfaceprops:SetPos(10, 90);
                check_surfaceprops:SetText("Surface Properties");
                check_surfaceprops:SetTextColor(THEME.text);
                check_surfaceprops:SetChecked(true);
                check_surfaceprops:SizeToContents();
            
                local check_weapons = vgui.Create("DCheckBoxLabel", top_bar);
                check_weapons:SetPos(160, 90);
                check_weapons:SetText("Weapon Config");
                check_weapons:SetTextColor(THEME.text);
                check_weapons:SetChecked(true);
                check_weapons:SizeToContents();
            
                local check_cvars = vgui.Create("DCheckBoxLabel", top_bar);
                check_cvars:SetPos(280, 90);
                check_cvars:SetText("CVars");
                check_cvars:SetTextColor(THEME.text);
                check_cvars:SetChecked(true);
                check_cvars:SizeToContents();
            
                local check_ricochet = vgui.Create("DCheckBoxLabel", top_bar);
                check_ricochet:SetPos(360, 90);
                check_ricochet:SetText("Ricochet Chances");
                check_ricochet:SetTextColor(THEME.text);
                check_ricochet:SetChecked(true);
                check_ricochet:SizeToContents();
            
                local btn_select_all = vgui.Create("DButton", top_bar);
                btn_select_all:SetText("Select All");
                btn_select_all:SetPos(10, 115);
                btn_select_all:SetSize(80, 25);
                btn_select_all:SetTextColor(THEME.text);
                btn_select_all.Paint = function(s, w, h)
                    draw.RoundedBox(4, 0, 0, w, h, s:IsHovered() and THEME.divider or THEME.bg_dark);
                end
                btn_select_all.DoClick = function()
                    check_surfaceprops:SetChecked(true);
                    check_weapons:SetChecked(true);
                    check_cvars:SetChecked(true);
                    check_ricochet:SetChecked(true);
                end
            
                local btn_select_none = vgui.Create("DButton", top_bar);
                btn_select_none:SetText("Select None");
                btn_select_none:SetPos(95, 115);
                btn_select_none:SetSize(80, 25);
                btn_select_none:SetTextColor(THEME.text);
                btn_select_none.Paint = function(s, w, h)
                    draw.RoundedBox(4, 0, 0, w, h, s:IsHovered() and THEME.divider or THEME.bg_dark);
                end
                btn_select_none.DoClick = function()
                    check_surfaceprops:SetChecked(false);
                    check_weapons:SetChecked(false);
                    check_cvars:SetChecked(false);
                    check_ricochet:SetChecked(false);
                end
            
                local btn_create = vgui.Create("DButton", top_bar);
                btn_create:SetText("Create Backup");
                btn_create:SetPos(320, 35);
                btn_create:SetSize(120, 25);
                btn_create:SetTextColor(THEME.text);
                btn_create.Paint = function(s, w, h)
                    draw.RoundedBox(4, 0, 0, w, h, s:IsHovered() and THEME.accent_hover or THEME.accent);
                end
            
                local scroll = vgui.Create("DScrollPanel", parent);
                scroll:Dock(FILL);
                scroll:GetCanvas():DockPadding(10, 10, 10, 10);
            
                local function CreateBackupCard(scroll_panel, filename, filepath, file_time, includes_str, backup_data, is_server, RefreshCallback)
                    local display_name = string.StripExtension(filename);
                    local date_str = os.date("%Y-%m-%d %H:%M:%S", file_time);
            
                    local card = scroll_panel:Add("DPanel");
                    card:Dock(TOP);
                    card:SetTall(90);
                    card:DockMargin(0, 0, 0, 5);
                    card.Paint = function(s, w, h)
                        draw.RoundedBox(4, 0, 0, w, h, THEME.bg_lighter);
                        if s:IsHovered() then
                            draw.RoundedBox(4, 0, 0, w, h, Color(255, 255, 255, 5));
                        end
                    end
            
                    local location_badge = vgui.Create("DLabel", card);
                    location_badge:SetText(is_server and "SERVER" or "CLIENT");
                    location_badge:SetFont("DermaDefaultBold");
                    location_badge:SetPos(10, 10);
                    location_badge:SetSize(60, 20);
                    location_badge:SetTextColor(is_server and Color(255, 200, 100) or Color(100, 200, 255));
            
                    local title = vgui.Create("DLabel", card);
                    title:SetText(display_name);
                    title:SetFont("DermaDefaultBold");
                    title:SetPos(75, 10);
                    title:SetSize(300, 20);
                    title:SetTextColor(THEME.text);
            
                    local info = vgui.Create("DLabel", card);
                    info:SetText("Created: " .. date_str);
                    info:SetPos(10, 35);
                    info:SetSize(400, 15);
                    info:SetTextColor(THEME.text_dim);
            
                    local info2 = vgui.Create("DLabel", card);
                    info2:SetText("Includes: " .. includes_str);
                    info2:SetPos(10, 53);
                    info2:SetSize(500, 15);
                    info2:SetTextColor(THEME.text_dim);
            
                    local btn_restore = vgui.Create("DButton", card);
                    btn_restore:SetText("RESTORE");
                    btn_restore:SetSize(80, 30);
                    btn_restore:SetTextColor(THEME.text);
                    btn_restore.Paint = function(s, w, h)
                        local col = s:IsHovered() and Color(46, 139, 87) or Color(60, 179, 113);
                        draw.RoundedBox(4, 0, 0, w, h, col);
                    end
            
                    local btn_delete = vgui.Create("DButton", card);
                    btn_delete:SetText("DELETE");
                    btn_delete:SetSize(80, 30);
                    btn_delete:SetTextColor(THEME.text);
                    btn_delete.Paint = function(s, w, h)
                        local col = s:IsHovered() and Color(180, 60, 60) or Color(150, 40, 40);
                        draw.RoundedBox(4, 0, 0, w, h, col);
                    end
            
                    card.PerformLayout = function(s, w, h)
                        btn_delete:SetPos(w - 90, h / 2 - 15);
                        btn_restore:SetPos(w - 180, h / 2 - 15);
                    end
            
                    btn_restore.DoClick = function()
                        local restore_frame = vgui.Create("DFrame");
                        restore_frame:SetSize(380, 220);
                        restore_frame:Center();
                        restore_frame:SetTitle("Restore Configuration");
                        restore_frame:MakePopup();
                        restore_frame.Paint = function(self, w, h)
                            draw.RoundedBox(4, 0, 0, w, h, THEME.bg_lighter);
                            draw.RoundedBox(4, 0, 0, w, 24, THEME.bg_dark);
                        end
                        
                        local lbl = vgui.Create("DLabel", restore_frame);
                        lbl:SetText("Select restore mode:");
                        lbl:SetPos(10, 35);
                        lbl:SetSize(360, 20);
                        lbl:SetTextColor(THEME.text);
                        lbl:SetFont("DermaDefaultBold");
                        
                        local radio_replace = vgui.Create("DCheckBoxLabel", restore_frame);
                        radio_replace:SetPos(20, 65);
                        radio_replace:SetText("Replace Mode (Clear and overwrite all settings)");
                        radio_replace:SetTextColor(THEME.text);
                        radio_replace:SetValue(true);
                        radio_replace:SizeToContents();
                        
                        local radio_merge = vgui.Create("DCheckBoxLabel", restore_frame);
                        radio_merge:SetPos(20, 95);
                        radio_merge:SetText("Merge Mode (Add/update without removing existing)");
                        radio_merge:SetTextColor(THEME.text);
                        radio_merge:SetValue(false);
                        radio_merge:SizeToContents();
                        
                        radio_replace.OnChange = function(s, val)
                            if val then radio_merge:SetValue(false); end
                        end
                        
                        radio_merge.OnChange = function(s, val)
                            if val then radio_replace:SetValue(false); end
                        end
                        
                        local btn_restore = vgui.Create("DButton", restore_frame);
                        btn_restore:SetText("Restore Backup");
                        btn_restore:SetPos(10, 145);
                        btn_restore:SetSize(180, 40);
                        btn_restore:SetTextColor(THEME.text);
                        btn_restore.Paint = function(me, w, h)
                            draw.RoundedBox(4, 0, 0, w, h, me:IsHovered() and Color(46, 139, 87) or Color(60, 179, 113));
                        end
                        btn_restore.DoClick = function()
                            local merge_mode = radio_merge:GetChecked();
                            
                            if backup_data then
                                local compressed_data = util.Compress(util.TableToJSON(backup_data));
                                local compressed_size = string.len(compressed_data);
                                local chunk_size = 65000;
                                local total_chunks = math.ceil(compressed_size / chunk_size);
                                
                                net.Start("traj_restore_config_start");
                                net.WriteUInt(total_chunks, 16);
                                net.WriteUInt(compressed_size, 32);
                                net.WriteBool(merge_mode);
                                net.SendToServer();
                                
                                local chunk_index = 0;
                                local function SendNextChunk()
                                    chunk_index = chunk_index + 1;
                                    if chunk_index > total_chunks then
                                        chat.AddText(THEME.accent, "[TrajSim] ", Color(255, 255, 255), "Backup '" .. display_name .. "' sent to server (" .. total_chunks .. " chunks, " .. (merge_mode and "merge" or "replace") .. " mode)");
                                        return;
                                    end
                                    
                                    local start_pos = (chunk_index - 1) * chunk_size + 1;
                                    local end_pos = math.min(start_pos + chunk_size - 1, compressed_size);
                                    local chunk = string.sub(compressed_data, start_pos, end_pos);
                                    
                                    net.Start("traj_restore_config_chunk");
                                    net.WriteUInt(chunk_index, 16);
                                    net.WriteUInt(string.len(chunk), 32);
                                    net.WriteData(chunk, string.len(chunk));
                                    net.SendToServer();
                                    
                                    timer.Simple(0.01, SendNextChunk);
                                end
                                
                                SendNextChunk();
                            elseif is_server then
                                RunConsoleCommand("traj_config_restore_json", display_name);
                            else
                                chat.AddText(THEME.accent, "[TrajSim] ", Color(255, 100, 100), "Failed to parse backup file!");
                            end
                            restore_frame:Close();
                        end
                        
                        local btn_cancel = vgui.Create("DButton", restore_frame);
                        btn_cancel:SetText("Cancel");
                        btn_cancel:SetPos(200, 145);
                        btn_cancel:SetSize(170, 40);
                        btn_cancel:SetTextColor(THEME.text);
                        btn_cancel.Paint = function(me, w, h)
                            draw.RoundedBox(4, 0, 0, w, h, me:IsHovered() and THEME.divider or THEME.bg_dark);
                        end
                        btn_cancel.DoClick = function()
                            restore_frame:Close();
                        end
                    end
            
                    btn_delete.DoClick = function()
                        if is_server then
                            chat.AddText(THEME.accent, "[TrajSim] ", Color(255, 100, 100), "Cannot delete server backups from client!");
                            return;
                        end
                        
                        Derma_Query("Are you sure you want to delete this backup? This cannot be undone.", "Confirm Delete", "Yes", function()
                            file.Delete(filepath);
                            chat.AddText(THEME.accent, "[TrajSim] ", Color(255, 255, 255), "Backup '" .. display_name .. "' deleted!");
                            RefreshCallback();
                        end, "No");
                    end
                end
            
                local function RefreshBackupList()
                    scroll:Clear();
            
                    local header_client = vgui.Create("DPanel", scroll);
                    header_client:Dock(TOP);
                    header_client:SetTall(30);
                    header_client:DockMargin(0, 0, 0, 5);
                    header_client.Paint = function(s, w, h)
                        draw.RoundedBox(4, 0, 0, w, h, THEME.bg_dark);
                        draw.SimpleText("CLIENT BACKUPS", "DermaDefaultBold", 10, h/2, Color(100, 200, 255), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER);
                    end
            
                    local files, dirs = file.Find(backup_dir .. "/*.json", "DATA");
            
                    if not files or #files == 0 then
                        local no_backups = vgui.Create("DLabel", scroll);
                        no_backups:SetText("No client backups found. Create one above!");
                        no_backups:SetTextColor(THEME.text_dim);
                        no_backups:Dock(TOP);
                        no_backups:DockMargin(10, 5, 10, 10);
                    else
                        table.sort(files, function(a, b) 
                            local time_a = file.Time(backup_dir .. "/" .. a, "DATA");
                            local time_b = file.Time(backup_dir .. "/" .. b, "DATA");
                            return time_a > time_b;
                        end);
            
                        for idx = 1, #files do
                            local filename = files[idx];
                            local filepath = backup_dir .. "/" .. filename;
                            local file_time = file.Time(filepath, "DATA");
            
                            local content = file.Read(filepath, "DATA");
                            local backup_data = content and util.JSONToTable(content);
                            local includes = "";
                            if backup_data then
                                local parts = {};
                                if backup_data.surfaceprops then table.insert(parts, "Surface Props"); end
                                if backup_data.weapon_config then table.insert(parts, "Weapons"); end
                                if backup_data.cvars then table.insert(parts, "CVars"); end
                                if backup_data.ricochet_mat_chance_multipliers then table.insert(parts, "Ricochet"); end
                                includes = #parts > 0 and table.concat(parts, ", ") or "Unknown";
                            end
            
                            CreateBackupCard(scroll, filename, filepath, file_time, includes, backup_data, false, RefreshBackupList);
                        end
                    end
            
                    local header_server = vgui.Create("DPanel", scroll);
                    header_server:Dock(TOP);
                    header_server:SetTall(30);
                    header_server:DockMargin(0, 15, 0, 5);
                    header_server.Paint = function(s, w, h)
                        draw.RoundedBox(4, 0, 0, w, h, THEME.bg_dark);
                        draw.SimpleText("SERVER BACKUPS", "DermaDefaultBold", 10, h/2, Color(255, 200, 100), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER);
                    end
            
                    local loading_label = vgui.Create("DLabel", scroll);
                    loading_label:SetText("Loading server backups...");
                    loading_label:SetTextColor(THEME.text_dim);
                    loading_label:Dock(TOP);
                    loading_label:DockMargin(10, 5, 10, 10);
            
                    net.Start("traj_query_configs");
                    net.SendToServer();
                end
            
                net.Receive("traj_query_configs", function()
                    local count = net.ReadUInt(16);
                    if not IsValid(scroll) then return; end
                        
                    local children = scroll:GetCanvas():GetChildren();
                    for i = 1, #children do
                        if children[i]:GetText() == "Loading server backups..." then
                            children[i]:Remove();
                            break;
                        end
                    end
                        
                    if count == 0 then
                        local no_backups = vgui.Create("DLabel", scroll);
                        no_backups:SetText("No server backups found.");
                        no_backups:SetTextColor(THEME.text_dim);
                        no_backups:Dock(TOP);
                        no_backups:DockMargin(10, 5, 10, 10);
                        return;
                    end
                        
                    for i = 1, count do
                        local filename = net.ReadString();
                        local file_time = tonumber(net.ReadString());
                        local includes_count = net.ReadUInt(8);
                        local includes = {};
                        for j = 1, includes_count do
                            table.insert(includes, net.ReadString());
                        end
                        local includes_str = #includes > 0 and table.concat(includes, ", ") or "Unknown";
                        CreateBackupCard(scroll, filename, nil, file_time, includes_str, nil, true, RefreshBackupList);
                    end
                end);
            
                btn_create.DoClick = function()
                    local name = string.Trim(entry_name:GetValue());
                    
                    if name == "" then
                        Derma_Message("Please enter a backup name.", "Missing Name", "OK");
                        return;
                    end
            
                    name = string.gsub(name, "[^%w%s%-_]", "");
                    
                    if name == "" then
                        Derma_Message("Please enter a valid backup name (alphanumeric characters only).", "Invalid Name", "OK");
                        return;
                    end
            
                    local flags = 0;
                    if check_surfaceprops:GetChecked() then flags = bit.bor(flags, 0x1); end
                    if check_weapons:GetChecked() then flags = bit.bor(flags, 0x2); end
                    if check_cvars:GetChecked() then flags = bit.bor(flags, 0x4); end
                    if check_ricochet:GetChecked() then flags = bit.bor(flags, 0x8); end
            
                    if flags == 0 then
                        Derma_Message("Please select at least one component to backup.", "Nothing Selected", "OK");
                        return;
                    end
            
                    RunConsoleCommand("traj_config_backup_json_flags", name, tostring(flags));
                    
                    timer.Simple(0.1, function()
                        RefreshBackupList();
                        entry_name:SetValue("");
                        chat.AddText(THEME.accent, "[TrajSim] ", Color(255, 255, 255), "Backup '" .. name .. "' created!");
                    end);
                end
            
                RefreshBackupList();
            end
        },
        {
            name = "Marketplace",
            icon = "icon16/server_compressed.png",
            lazy_load = true,
            custom_draw = function(parent)
                local marketplace_search_url = "https://" .. GetConVar("traj_marketplace_base_url"):GetString() .. "/configs/search";
                local api_base = "https://" .. GetConVar("traj_marketplace_base_url"):GetString() .. "/";
                local current_sort = "date";
                local current_auth_user = nil;
                local current_view = "browse";
                
                local top_bar = vgui.Create("DPanel", parent);
                top_bar:Dock(TOP);
                top_bar:SetTall(80);
                top_bar:DockMargin(0, 0, 0, 5);
                top_bar.Paint = function(s, w, h)
                    draw.RoundedBox(0, 0, 0, w, h, THEME.bg_lighter);
                    draw.RoundedBox(0, 0, h - 1, w, 1, THEME.divider);
                end
            
                local scroll = vgui.Create("DScrollPanel", parent);
                scroll:Dock(FILL);
                scroll:GetCanvas():DockPadding(10, 10, 10, 10);

                local btn_login = nil;
                local btn_browse = nil;
                local btn_my_configs = nil;
                local btn_upload = nil;
                local search = nil;
                local sort_combo = nil;

                local function GetAuthHeaders()
                    local key = cookie.GetString("traj_api_key");
                    if key and key ~= "" then
                        return { ["Authorization"] = "Bearer " .. key };
                    end
                    return {};
                end

                local function UpdateLoginButton(status, user_data)
                    if not IsValid(btn_login) then return; end

                    if status == "loading" then
                        btn_login:SetText("...");
                        btn_login:SetEnabled(false);
                        btn_login.user_data = nil;
                    elseif status == "logged_in" and user_data then
                        btn_login:SetText(string.sub(user_data.username or "Unknown", 1, 12));
                        btn_login:SetEnabled(true);
                        btn_login.user_data = user_data;
                        btn_login.is_logged_in = true;
                        btn_login:SetTooltip("Logged in as " .. (user_data.username or "Unknown") .. ". Click to logout.");
                        
                        if IsValid(btn_my_configs) then
                            btn_my_configs:SetEnabled(true);
                        end
                        if IsValid(btn_upload) then
                            btn_upload:SetEnabled(true);
                        end
                    else
                        btn_login:SetText("Login");
                        btn_login:SetEnabled(true);
                        btn_login.user_data = nil;
                        btn_login.is_logged_in = false;
                        btn_login:SetTooltip("Click to enter API Key");
                        
                        if IsValid(btn_my_configs) then
                            btn_my_configs:SetEnabled(false);
                        end
                        if IsValid(btn_upload) then
                            btn_upload:SetEnabled(false);
                        end
                    end
                end

                local function VerifyAuthKey(key)
                    if not key or key == "" then 
                        UpdateLoginButton("logged_out");
                        return;
                    end

                    UpdateLoginButton("loading");

                    http.Fetch(api_base .. "users/me",
                        function(body, len, headers, code)
                            if code == 200 then
                                local data = util.JSONToTable(body);
                                current_auth_user = data;
                                UpdateLoginButton("logged_in", data);
                            elseif code ~= 429 then -- rate limit
                                cookie.Delete("projectile_api_key");
                                current_auth_user = nil;
                                UpdateLoginButton("logged_out");
                            else
                                current_auth_user = nil;
                                UpdateLoginButton("logged_out");
                                chat.AddText(THEME.accent, "[TrajSim] ", Color(255, 100, 100), "Rate limit exceeded. Please try again later.");
                            end
                        end,
                        function(err)
                            UpdateLoginButton("logged_out");
                        end,
                        { ["Authorization"] = "Bearer " .. key }
                    );
                end

                local function DeleteConfig(config_id, callback)
                    local headers = GetAuthHeaders();
                    
                    HTTP({
                        url = api_base .. "delete-config",
                        method = "POST",
                        headers = headers,
                        body = util.TableToJSON({ id = config_id }),
                        type = "application/json",
                        success = function(code, body, headers)
                            if code == 200 then
                                chat.AddText(THEME.accent, "[TrajSim] ", Color(255, 255, 255), "Config deleted successfully!");
                                if callback then callback(true); end
                            else
                                local data = util.JSONToTable(body) or {};
                                chat.AddText(THEME.accent, "[TrajSim] ", Color(255, 100, 100), "Delete failed: " .. (data.error or "Unknown error"));
                                if callback then callback(false); end
                            end
                        end,
                        failed = function(err)
                            chat.AddText(THEME.accent, "[TrajSim] ", Color(255, 100, 100), "Delete request failed!");
                            if callback then callback(false); end
                        end
                    });
                end

                local function UpdateConfig(config_id, config_data, config_name, callback)
                    local headers = GetAuthHeaders();
                    
                    HTTP({
                        url = api_base .. "update-config",
                        method = "POST",
                        headers = headers,
                        body = util.TableToJSON({
                            id = config_id,
                            config = config_data,
                            version = "1.0.0"
                        }),
                        type = "application/json",
                        success = function(code, body, headers)
                            if code == 200 then
                                chat.AddText(THEME.accent, "[TrajSim] ", Color(255, 255, 255), "Config '" .. config_name .. "' updated successfully!");
                                if callback then callback(true); end
                            else
                                local data = util.JSONToTable(body) or {};
                                chat.AddText(THEME.accent, "[TrajSim] ", Color(255, 100, 100), "Update failed: " .. (data.error or "Unknown error"));
                                if callback then callback(false); end
                            end
                        end,
                        failed = function(err)
                            chat.AddText(THEME.accent, "[TrajSim] ", Color(255, 100, 100), "Update request failed!");
                            if callback then callback(false); end
                        end
                    });
                end

                local function UploadConfig(config_name, config_data, callback)
                    local headers = GetAuthHeaders();
                    
                    HTTP({
                        url = api_base .. "upload-config",
                        method = "POST",
                        headers = headers,
                        body = util.TableToJSON({
                            config_name = config_name,
                            config = config_data,
                            flags = 0,
                            version = "1.0.0"
                        }),
                        type = "application/json",
                        success = function(code, body, headers)
                            if code == 201 then
                                local data = util.JSONToTable(body);
                                chat.AddText(THEME.accent, "[TrajSim] ", Color(255, 255, 255), "Config uploaded successfully! ID: " .. (data.id or "unknown"));
                                if callback then callback(true); end
                            else
                                local data = util.JSONToTable(body) or {};
                                chat.AddText(THEME.accent, "[TrajSim] ", Color(255, 100, 100), "Upload failed: " .. (data.error or "Unknown error"));
                                if callback then callback(false); end
                            end
                        end,
                        failed = function(err)
                            chat.AddText(THEME.accent, "[TrajSim] ", Color(255, 100, 100), "Upload request failed!");
                            if callback then callback(false); end
                        end
                    });
                end
            
                local function LoadMarketplace(query, my_configs_only)
                    scroll:Clear();
                    
                    local fetch_url = string.format("%s?limit=100&sort_by=%s&order=desc", marketplace_search_url, current_sort);
                    
                    if my_configs_only and current_auth_user and current_auth_user.steamid then
                        fetch_url = fetch_url .. "&steamid=" .. current_auth_user.steamid;
                    end
                    
                    if query and query ~= "" then
                        fetch_url = fetch_url .. "&name=" .. string.Replace(query, " ", "%20");
                    end
                    
                    local headers = GetAuthHeaders();
            
                    http.Fetch(fetch_url, function(body, len, headers, code)
                        if not IsValid(scroll) then return end
                        local data = util.JSONToTable(body);
                        if not data then return; end
            
                        if #data == 0 then
                            local empty_lbl = scroll:Add("DLabel");
                            empty_lbl:Dock(TOP);
                            empty_lbl:SetText(my_configs_only and "You haven't uploaded any configs yet." or "No configs found.");
                            empty_lbl:SetTextColor(THEME.text_dim);
                            empty_lbl:SetContentAlignment(5);
                            empty_lbl:SetTall(100);
                            return;
                        end
            
                        for idx = 1, #data do
                            local cfg = data[idx];
                            local is_owner = current_auth_user and current_auth_user.steamid == cfg.steamid;
                            
                            local card = scroll:Add("DPanel");
                            card:Dock(TOP);
                            card:SetTall(is_owner and 105 or 85);
                            card:DockMargin(0, 0, 0, 5);
                            card.Paint = function(s, w, h)
                                draw.RoundedBox(4, 0, 0, w, h, THEME.bg_lighter);
                                if s:IsHovered() then
                                    draw.RoundedBox(4, 0, 0, w, h, Color(255, 255, 255, 5));
                                end
                            end
            
                            local title = vgui.Create("DLabel", card);
                            title:SetText(cfg.name or "Unnamed Config");
                            title:SetFont("DermaDefaultBold");
                            title:SetPos(10, 10);
                            title:SetSize(400, 20);
                            title:SetTextColor(THEME.text);
            
                            local info = vgui.Create("DLabel", card);
                            local date_str = string.sub(cfg.created_at or "", 1, 10);
                            local rating_display = string.format("+%d / -%d", cfg.thumbs_up or 0, cfg.thumbs_down or 0);
                            info:SetText(string.format("By: %s  |  Rating: %s  |  Date: %s", cfg.username or "Unknown", rating_display, date_str));
                            info:SetPos(10, 32);
                            info:SetSize(500, 15);
                            info:SetTextColor(THEME.text_dim);

                            local includes = vgui.Create("DLabel", card);
                            local includes_parts = {};
                            if cfg.config then
                                if cfg.config.surfaceprops then table.insert(includes_parts, "Surface Props"); end
                                if cfg.config.weapon_config then table.insert(includes_parts, "Weapons"); end
                                if cfg.config.cvars then table.insert(includes_parts, "CVars"); end
                                if cfg.config.ricochet_mat_chance_multipliers then table.insert(includes_parts, "Ricochet"); end
                            end
                            local includes_text = #includes_parts > 0 and ("Includes: " .. table.concat(includes_parts, ", ")) or "Empty Config";
                            includes:SetText(includes_text);
                            includes:SetPos(10, 47);
                            includes:SetSize(500, 15);
                            includes:SetTextColor(Color(100, 200, 255));

                            if is_owner then
                                local owner_badge = vgui.Create("DLabel", card);
                                owner_badge:SetText("YOUR CONFIG");
                                owner_badge:SetPos(10, 65);
                                owner_badge:SetSize(100, 15);
                                owner_badge:SetFont("DermaDefaultBold");
                                owner_badge:SetTextColor(Color(60, 179, 113));
                            end
            
                            local btn_install = vgui.Create("DButton", card);
                            btn_install:SetText("INSTALL");
                            btn_install:SetSize(80, 30);
                            btn_install:SetTextColor(THEME.text);
                            btn_install.Paint = function(s, w, h)
                                local col = s:IsHovered() and THEME.accent_hover or THEME.accent;
                                draw.RoundedBox(4, 0, 0, w, h, col);
                            end
                            
                                btn_install.DoClick = function()
                                local confirm_frame = vgui.Create("DFrame");
                                confirm_frame:SetSize(380, 280);
                                confirm_frame:Center();
                                confirm_frame:SetTitle("Confirm Installation");
                                confirm_frame:MakePopup();
                                confirm_frame.Paint = function(self, w, h)
                                    draw.RoundedBox(4, 0, 0, w, h, THEME.bg_lighter);
                                    draw.RoundedBox(4, 0, 0, w, 24, THEME.bg_dark);
                                end

                                local lbl = vgui.Create("DLabel", confirm_frame);
                                lbl:SetText("Apply configuration: " .. cfg.name);
                                lbl:SetFont("DermaDefaultBold");
                                lbl:SetPos(10, 35);
                                lbl:SetSize(360, 20);
                                lbl:SetTextColor(THEME.text);

                                local includes_text = "This will apply:\n\n" .. includes_text;
                                local includes_lbl = vgui.Create("DLabel", confirm_frame);
                                includes_lbl:SetText(includes_text);
                                includes_lbl:SetPos(10, 65);
                                includes_lbl:SetSize(360, 60);
                                includes_lbl:SetTextColor(Color(100, 200, 255));
                                includes_lbl:SetWrap(true);
                                includes_lbl:SetAutoStretchVertical(true);
                                
                                local mode_lbl = vgui.Create("DLabel", confirm_frame);
                                mode_lbl:SetText("Select installation mode:");
                                mode_lbl:SetPos(10, 140);
                                mode_lbl:SetSize(360, 20);
                                mode_lbl:SetTextColor(THEME.text);
                                mode_lbl:SetFont("DermaDefaultBold");
                                
                                local radio_replace = vgui.Create("DCheckBoxLabel", confirm_frame);
                                radio_replace:SetPos(20, 165);
                                radio_replace:SetText("Replace Mode (Clear and overwrite all settings)");
                                radio_replace:SetTextColor(THEME.text);
                                radio_replace:SetValue(true);
                                radio_replace:SizeToContents();
                                
                                local radio_merge = vgui.Create("DCheckBoxLabel", confirm_frame);
                                radio_merge:SetPos(20, 190);
                                radio_merge:SetText("Merge Mode (Add/update without removing existing)");
                                radio_merge:SetTextColor(THEME.text);
                                radio_merge:SetValue(false);
                                radio_merge:SizeToContents();
                                
                                radio_replace.OnChange = function(s, val)
                                    if val then radio_merge:SetValue(false); end
                                end
                                
                                radio_merge.OnChange = function(s, val)
                                    if val then radio_replace:SetValue(false); end
                                end

                                local btn_yes = vgui.Create("DButton", confirm_frame);
                                btn_yes:SetText("Apply Config");
                                btn_yes:SetPos(10, 225);
                                btn_yes:SetSize(180, 40);
                                btn_yes:SetTextColor(THEME.text);
                                btn_yes.Paint = function(me, w, h)
                                    draw.RoundedBox(4, 0, 0, w, h, me:IsHovered() and Color(46, 139, 87) or Color(60, 179, 113));
                                end
                                btn_yes.DoClick = function()
                                    local merge_mode = radio_merge:GetChecked();
                                    
                                    if cfg.config then
                                        local compressed_data = util.Compress(util.TableToJSON(cfg.config));
                                        local compressed_size = string.len(compressed_data);
                                        local chunk_size = 65000;
                                        local total_chunks = math.ceil(compressed_size / chunk_size);
                                        
                                        net.Start("traj_restore_config_start");
                                        net.WriteUInt(total_chunks, 16);
                                        net.WriteUInt(compressed_size, 32);
                                        net.WriteBool(merge_mode);
                                        net.SendToServer();
                                        
                                        local chunk_index = 0;
                                        local function SendNextChunk()
                                            chunk_index = chunk_index + 1;
                                            if chunk_index > total_chunks then
                                                chat.AddText(THEME.accent, "[TrajSim] ", Color(255, 255, 255), "Config '" .. cfg.name .. "' installed (" .. total_chunks .. " chunks, " .. (merge_mode and "merge" or "replace") .. " mode)");
                                                return;
                                            end
                                            
                                            local start_pos = (chunk_index - 1) * chunk_size + 1;
                                            local end_pos = math.min(start_pos + chunk_size - 1, compressed_size);
                                            local chunk = string.sub(compressed_data, start_pos, end_pos);
                                            
                                            net.Start("traj_restore_config_chunk");
                                            net.WriteUInt(chunk_index, 16);
                                            net.WriteUInt(string.len(chunk), 32);
                                            net.WriteData(chunk, string.len(chunk));
                                            net.SendToServer();
                                            
                                            timer.Simple(0.01, SendNextChunk);
                                        end
                                        
                                        SendNextChunk();
                                    end
                                    confirm_frame:Close();
                                end

                                local btn_no = vgui.Create("DButton", confirm_frame);
                                btn_no:SetText("Cancel");
                                btn_no:SetPos(200, 225);
                                btn_no:SetSize(170, 40);
                                btn_no:SetTextColor(THEME.text);
                                btn_no.Paint = function(me, w, h)
                                    draw.RoundedBox(4, 0, 0, w, h, me:IsHovered() and THEME.divider or THEME.bg_dark);
                                end
                                btn_no.DoClick = function()
                                    confirm_frame:Close();
                                end
                            end

                            if is_owner then
                                local btn_update = vgui.Create("DButton", card);
                                btn_update:SetText("UPDATE");
                                btn_update:SetSize(80, 30);
                                btn_update:SetTextColor(THEME.text);
                                btn_update.Paint = function(s, w, h)
                                    local col = s:IsHovered() and Color(255, 140, 0) or Color(255, 165, 0);
                                    draw.RoundedBox(4, 0, 0, w, h, col);
                                end
                                
                                btn_update.DoClick = function()
                                    local frame = vgui.Create("DFrame");
                                    frame:SetSize(400, 340);
                                    frame:Center();
                                    frame:SetTitle("Update Configuration");
                                    frame:MakePopup();
                                    frame.Paint = function(self, w, h)
                                        draw.RoundedBox(4, 0, 0, w, h, THEME.bg_lighter);
                                        draw.RoundedBox(4, 0, 0, w, 24, THEME.bg_dark);
                                    end

                                    local lbl = vgui.Create("DLabel", frame);
                                    lbl:SetText("Updating: " .. cfg.name);
                                    lbl:SetFont("DermaDefaultBold");
                                    lbl:SetPos(10, 35);
                                    lbl:SetSize(380, 20);
                                    lbl:SetTextColor(THEME.text);

                                    local lbl_include = vgui.Create("DLabel", frame);
                                    lbl_include:SetText("Select what to include:");
                                    lbl_include:SetPos(10, 60);
                                    lbl_include:SetSize(380, 20);
                                    lbl_include:SetTextColor(THEME.text);

                                    local check_surfaceprops = vgui.Create("DCheckBoxLabel", frame);
                                    check_surfaceprops:SetPos(10, 85);
                                    check_surfaceprops:SetText("Surface Properties");
                                    check_surfaceprops:SetValue(1);
                                    check_surfaceprops:SetTextColor(THEME.text);
                                    check_surfaceprops:SizeToContents();

                                    local check_weapons = vgui.Create("DCheckBoxLabel", frame);
                                    check_weapons:SetPos(10, 110);
                                    check_weapons:SetText("Weapon Configurations");
                                    check_weapons:SetValue(1);
                                    check_weapons:SetTextColor(THEME.text);
                                    check_weapons:SizeToContents();

                                    local check_cvars = vgui.Create("DCheckBoxLabel", frame);
                                    check_cvars:SetPos(10, 135);
                                    check_cvars:SetText("ConVars");
                                    check_cvars:SetValue(1);
                                    check_cvars:SetTextColor(THEME.text);
                                    check_cvars:SizeToContents();

                                    local check_ricochet = vgui.Create("DCheckBoxLabel", frame);
                                    check_ricochet:SetPos(10, 160);
                                    check_ricochet:SetText("Ricochet Multipliers");
                                    check_ricochet:SetValue(1);
                                    check_ricochet:SetTextColor(THEME.text);
                                    check_ricochet:SizeToContents();

                                    local divider = vgui.Create("DPanel", frame);
                                    divider:SetPos(10, 195);
                                    divider:SetSize(380, 1);
                                    divider.Paint = function(s, w, h)
                                        draw.RoundedBox(0, 0, 0, w, h, THEME.divider);
                                    end

                                    local lbl_or = vgui.Create("DLabel", frame);
                                    lbl_or:SetText("Or update from a saved backup:");
                                    lbl_or:SetPos(10, 205);
                                    lbl_or:SetSize(380, 20);
                                    lbl_or:SetTextColor(THEME.text_dim);

                                    local backup_combo = vgui.Create("DComboBox", frame);
                                    backup_combo:SetPos(10, 230);
                                    backup_combo:SetSize(380, 25);
                                    backup_combo:AddChoice("-- Use Current Settings --", nil);
                                    
                                    local files, dirs = file.Find("traj/backup/*.json", "DATA");
                                    if files and #files > 0 then
                                        table.sort(files, function(a, b) 
                                            local time_a = file.Time("traj/backup/" .. a, "DATA");
                                            local time_b = file.Time("traj/backup/" .. b, "DATA");
                                            return time_a > time_b;
                                        end);
                                        
                                        for idx = 1, #files do
                                            backup_combo:AddChoice(files[idx], files[idx]);
                                        end
                                    end
                                    backup_combo:ChooseOptionID(1);

                                    local lbl_warning = vgui.Create("DLabel", frame);
                                    lbl_warning:SetText("Note: This will replace the config on the server.");
                                    lbl_warning:SetPos(10, 265);
                                    lbl_warning:SetSize(380, 20);
                                    lbl_warning:SetTextColor(Color(255, 200, 100));
                                    lbl_warning:SetFont("DermaDefaultBold");

                                    local btn_confirm = vgui.Create("DButton", frame);
                                    btn_confirm:SetText("Update on Marketplace");
                                    btn_confirm:SetPos(10, 295);
                                    btn_confirm:SetSize(380, 35);
                                    btn_confirm:SetTextColor(THEME.text);
                                    btn_confirm.Paint = function(me, w, h)
                                        draw.RoundedBox(4, 0, 0, w, h, me:IsHovered() and Color(255, 140, 0) or Color(255, 165, 0));
                                    end
                                    btn_confirm.DoClick = function()
                                        local config_data;
                                        local _, selected_file = backup_combo:GetSelected();
                                        
                                        if selected_file then
                                            local content = file.Read("traj/backup/" .. selected_file, "DATA");
                                            config_data = content and util.JSONToTable(content);
                                            if not config_data then
                                                Derma_Message("Failed to read backup file.", "Error", "OK");
                                                return;
                                            end
                                        else
                                            config_data = {};
                                            if check_surfaceprops:GetChecked() then
                                                config_data.surfaceprops = traj_backup_config("json", TRAJ_BACKUP_SURFACEPROPS).surfaceprops;
                                            end
                                            if check_weapons:GetChecked() then
                                                config_data.weapon_config = traj_backup_config("json", TRAJ_BACKUP_WEAPON_CONFIG).weapon_config;
                                            end
                                            if check_cvars:GetChecked() then
                                                config_data.cvars = traj_backup_config("json", TRAJ_BACKUP_CVARS).cvars;
                                            end
                                            if check_ricochet:GetChecked() then
                                                config_data.ricochet_mat_chance_multipliers = traj_backup_config("json", TRAJ_BACKUP_RICOCHET_CHANCES).ricochet_mat_chance_multipliers;
                                            end
                                        end

                                        UpdateConfig(cfg.id, config_data, cfg.name, function(success)
                                            if success then
                                                LoadMarketplace(search:GetValue(), my_configs_only);
                                            end
                                        end);
                                        frame:Close();
                                    end
                                end

                                local btn_delete = vgui.Create("DButton", card);
                                btn_delete:SetText("DELETE");
                                btn_delete:SetSize(80, 30);
                                btn_delete:SetTextColor(THEME.text);
                                btn_delete.Paint = function(s, w, h)
                                    local col = s:IsHovered() and Color(139, 0, 0) or Color(178, 34, 34);
                                    draw.RoundedBox(4, 0, 0, w, h, col);
                                end
                                
                                btn_delete.DoClick = function()
                                    Derma_Query("Permanently delete '" .. cfg.name .. "'?", "Confirm Deletion", "Yes", function()
                                        DeleteConfig(cfg.id, function(success)
                                            if success then
                                                LoadMarketplace(search:GetValue(), my_configs_only);
                                            end
                                        end);
                                    end, "No")
                                end

                                card.PerformLayout = function(s, w, h)
                                    btn_install:SetPos(w - 90, 10);
                                    btn_update:SetPos(w - 180, 10);
                                    btn_delete:SetPos(w - 90, 65);
                                end
                            else
                                card.PerformLayout = function(s, w, h)
                                    btn_install:SetPos(w - 90, h / 2 - 15);
                                end
                            end
                        end
                    end, function(err)
                        if IsValid(scroll) then
                            scroll:Clear();
                            local error_lbl = scroll:Add("DLabel");
                            error_lbl:Dock(TOP);
                            error_lbl:SetText("Failed to load configs: " .. err);
                            error_lbl:SetTextColor(Color(255, 100, 100));
                            error_lbl:SetContentAlignment(5);
                            error_lbl:SetTall(100);
                        end
                    end, headers);
                end

                btn_browse = vgui.Create("DButton", top_bar);
                btn_browse:SetText("Browse All");
                btn_browse:SetSize(100, 25);
                btn_browse:SetPos(10, 10);
                btn_browse:SetTextColor(THEME.text);
                btn_browse.Paint = function(s, w, h)
                    local col = current_view == "browse" and THEME.accent or THEME.bg_dark;
                    if s:IsHovered() then
                        col = current_view == "browse" and THEME.accent_hover or THEME.divider;
                    end
                    draw.RoundedBox(4, 0, 0, w, h, col);
                end
                btn_browse.DoClick = function()
                    current_view = "browse";
                    LoadMarketplace(search:GetValue(), false);
                end

                btn_my_configs = vgui.Create("DButton", top_bar);
                btn_my_configs:SetText("My Configs");
                btn_my_configs:SetSize(100, 25);
                btn_my_configs:SetPos(120, 10);
                btn_my_configs:SetTextColor(THEME.text);
                btn_my_configs:SetEnabled(false);
                btn_my_configs.Paint = function(s, w, h)
                    local col = current_view == "my_configs" and THEME.accent or THEME.bg_dark;
                    if s:IsHovered() and s:IsEnabled() then
                        col = current_view == "my_configs" and THEME.accent_hover or THEME.divider;
                    end
                    if not s:IsEnabled() then
                        col = Color(30, 30, 30);
                    end
                    draw.RoundedBox(4, 0, 0, w, h, col);
                end
                btn_my_configs.DoClick = function()
                    current_view = "my_configs";
                    LoadMarketplace(search:GetValue(), true);
                end

                btn_upload = vgui.Create("DButton", top_bar);
                btn_upload:SetText("Upload Current");
                btn_upload:SetSize(120, 25);
                btn_upload:SetPos(230, 10);
                btn_upload:SetTextColor(THEME.text);
                btn_upload:SetEnabled(false);
                btn_upload.Paint = function(s, w, h)
                    local col = THEME.bg_dark;
                    if s:IsEnabled() then
                        col = s:IsHovered() and Color(46, 139, 87) or Color(60, 179, 113);
                    else
                        col = Color(30, 30, 30);
                    end
                    draw.RoundedBox(4, 0, 0, w, h, col);
                end
                btn_upload.DoClick = function()
                    local frame = vgui.Create("DFrame");
                    frame:SetSize(400, 340);
                    frame:Center();
                    frame:SetTitle("Upload Configuration");
                    frame:MakePopup();
                    frame.Paint = function(self, w, h)
                        draw.RoundedBox(4, 0, 0, w, h, THEME.bg_lighter);
                        draw.RoundedBox(4, 0, 0, w, 24, THEME.bg_dark);
                    end

                    local lbl = vgui.Create("DLabel", frame);
                    lbl:SetText("Enter a name for your config:");
                    lbl:SetPos(10, 35);
                    lbl:SetSize(380, 20);
                    lbl:SetTextColor(THEME.text);

                    local entry = vgui.Create("DTextEntry", frame);
                    entry:SetPos(10, 60);
                    entry:SetSize(380, 25);
                    entry:SetPlaceholderText("My Awesome Config");

                    local lbl_include = vgui.Create("DLabel", frame);
                    lbl_include:SetText("Select what to include:");
                    lbl_include:SetPos(10, 95);
                    lbl_include:SetSize(380, 20);
                    lbl_include:SetTextColor(THEME.text);

                    local check_surfaceprops = vgui.Create("DCheckBoxLabel", frame);
                    check_surfaceprops:SetPos(10, 120);
                    check_surfaceprops:SetText("Surface Properties");
                    check_surfaceprops:SetValue(1);
                    check_surfaceprops:SetTextColor(THEME.text);
                    check_surfaceprops:SizeToContents();

                    local check_weapons = vgui.Create("DCheckBoxLabel", frame);
                    check_weapons:SetPos(10, 145);
                    check_weapons:SetText("Weapon Configurations");
                    check_weapons:SetValue(1);
                    check_weapons:SetTextColor(THEME.text);
                    check_weapons:SizeToContents();

                    local check_cvars = vgui.Create("DCheckBoxLabel", frame);
                    check_cvars:SetPos(10, 170);
                    check_cvars:SetText("ConVars");
                    check_cvars:SetValue(1);
                    check_cvars:SetTextColor(THEME.text);
                    check_cvars:SizeToContents();

                    local check_ricochet = vgui.Create("DCheckBoxLabel", frame);
                    check_ricochet:SetPos(10, 195);
                    check_ricochet:SetText("Ricochet Multipliers");
                    check_ricochet:SetValue(1);
                    check_ricochet:SetTextColor(THEME.text);
                    check_ricochet:SizeToContents();

                    local divider = vgui.Create("DPanel", frame);
                    divider:SetPos(10, 230);
                    divider:SetSize(380, 1);
                    divider.Paint = function(s, w, h)
                        draw.RoundedBox(0, 0, 0, w, h, THEME.divider);
                    end

                    local lbl_or = vgui.Create("DLabel", frame);
                    lbl_or:SetText("Or upload from a saved backup:");
                    lbl_or:SetPos(10, 240);
                    lbl_or:SetSize(380, 20);
                    lbl_or:SetTextColor(THEME.text_dim);

                    local backup_combo = vgui.Create("DComboBox", frame);
                    backup_combo:SetPos(10, 265);
                    backup_combo:SetSize(380, 25);
                    backup_combo:AddChoice("-- Use Current Settings --", nil);
                    
                    local files, dirs = file.Find("traj/backup/*.json", "DATA");
                    if files and #files > 0 then
                        table.sort(files, function(a, b) 
                            local time_a = file.Time("traj/backup/" .. a, "DATA");
                            local time_b = file.Time("traj/backup/" .. b, "DATA");
                            return time_a > time_b;
                        end);
                        
                        for idx = 1, #files do
                            backup_combo:AddChoice(files[idx], files[idx]);
                        end
                    end
                    backup_combo:ChooseOptionID(1);

                    local btn_confirm = vgui.Create("DButton", frame);
                    btn_confirm:SetText("Upload to Marketplace");
                    btn_confirm:SetPos(10, 300);
                    btn_confirm:SetSize(380, 35);
                    btn_confirm:SetTextColor(THEME.text);
                    btn_confirm.Paint = function(me, w, h)
                        draw.RoundedBox(4, 0, 0, w, h, me:IsHovered() and Color(46, 139, 87) or Color(60, 179, 113));
                    end
                    btn_confirm.DoClick = function()
                        local name = string.Trim(entry:GetValue());
                        if name == "" then
                            Derma_Message("Please enter a config name.", "Missing Name", "OK");
                            return;
                        end

                        local config_data;
                        local _, selected_file = backup_combo:GetSelected();
                        
                        if selected_file then
                            local content = file.Read("traj/backup/" .. selected_file, "DATA");
                            config_data = content and util.JSONToTable(content);
                            if not config_data then
                                Derma_Message("Failed to read backup file.", "Error", "OK");
                                return;
                            end
                        else
                            config_data = {};
                            if check_surfaceprops:GetChecked() then
                                config_data.surfaceprops = traj_backup_config("json", TRAJ_BACKUP_SURFACEPROPS).surfaceprops;
                            end
                            if check_weapons:GetChecked() then
                                config_data.weapon_config = traj_backup_config("json", TRAJ_BACKUP_WEAPON_CONFIG).weapon_config;
                            end
                            if check_cvars:GetChecked() then
                                config_data.cvars = traj_backup_config("json", TRAJ_BACKUP_CVARS).cvars;
                            end
                            if check_ricochet:GetChecked() then
                                config_data.ricochet_mat_chance_multipliers = traj_backup_config("json", TRAJ_BACKUP_RICOCHET_CHANCES).ricochet_mat_chance_multipliers;
                            end
                        end

                        UploadConfig(name, config_data, function(success)
                            if success and current_view == "my_configs" then
                                LoadMarketplace(search:GetValue(), true);
                            end
                        end);
                        frame:Close();
                    end
                end
            
                search = vgui.Create("DTextEntry", top_bar);
                search:SetSize(200, 25);
                search:SetPos(10, 45);
                search:SetPlaceholderText("Search...");
                search.OnEnter = function(s) LoadMarketplace(s:GetValue(), current_view == "my_configs"); end
                search.Paint = function(s, w, h)
                    draw.RoundedBox(4, 0, 0, w, h, THEME.bg_dark);
                    s:DrawTextEntryText(THEME.text, THEME.accent, THEME.text);
                    if s:GetValue() == "" then
                        draw.SimpleText(s:GetPlaceholderText(), "DermaDefault", 5, h / 2, THEME.text_dim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER);
                    end
                end
            
                local sort_label = vgui.Create("DLabel", top_bar);
                sort_label:SetText("Sort:");
                sort_label:SetPos(220, 45);
                sort_label:SetSize(35, 25);
                sort_label:SetTextColor(THEME.text_dim);
            
                sort_combo = vgui.Create("DComboBox", top_bar);
                sort_combo:SetSize(100, 25);
                sort_combo:SetPos(255, 45);
                sort_combo:AddChoice("Newest", "date");
                sort_combo:AddChoice("Rating", "rating");
                sort_combo:AddChoice("Name", "name");
                sort_combo:ChooseOptionID(1);
                sort_combo.OnSelect = function(s, idx, val, data)
                    current_sort = data;
                    LoadMarketplace(search:GetValue(), current_view == "my_configs");
                end
            
                local btn_refresh = vgui.Create("DButton", top_bar);
                btn_refresh:SetText("Refresh");
                btn_refresh:SetSize(80, 25);
                btn_refresh:SetPos(365, 45);
                btn_refresh:SetTextColor(THEME.text);
                btn_refresh.DoClick = function() LoadMarketplace(search:GetValue(), current_view == "my_configs"); end
                btn_refresh.Paint = function(s, w, h)
                    draw.RoundedBox(4, 0, 0, w, h, s:IsHovered() and THEME.divider or THEME.bg_dark);
                end

                btn_login = vgui.Create("DButton", top_bar);
                btn_login:SetText("Login");
                btn_login:SetSize(100, 25);
                btn_login:SetPos(455, 45);
                btn_login:SetTextColor(THEME.text);
                btn_login.Paint = function(s, w, h)
                    local col = THEME.bg_dark;
                    if s.is_logged_in then
                        col = s:IsHovered() and Color(46, 139, 87) or Color(60, 179, 113);
                    else
                        col = s:IsHovered() and THEME.accent_hover or THEME.accent;
                    end
                    draw.RoundedBox(4, 0, 0, w, h, col)
                end
                btn_login.DoClick = function(s)
                    if s.is_logged_in then
                        Derma_Query("Logout?", "Logout", "Yes", function()
                            cookie.Delete("projectile_api_key");
                            current_auth_user = nil;
                            UpdateLoginButton("logged_out");
                            if current_view == "my_configs" then
                                current_view = "browse";
                                LoadMarketplace(search:GetValue(), false);
                            end
                        end, "Cancel")
                    else
                        local frame = vgui.Create("DFrame");
                        frame:SetSize(300, 185);
                        frame:Center();
                        frame:SetTitle("ProjectileMod Login");
                        frame:MakePopup();
                        frame.Paint = function(self, w, h)
                            draw.RoundedBox(4, 0, 0, w, h, THEME.bg_lighter);
                            draw.RoundedBox(4, 0, 0, w, 24, THEME.bg_dark);
                        end

                        local lbl_step1 = vgui.Create("DLabel", frame);
                        lbl_step1:SetText("1. Open browser to get API Key:");
                        lbl_step1:SetPos(10, 35);
                        lbl_step1:SetSize(280, 15);
                        lbl_step1:SetTextColor(THEME.text);

                        local btn_browser = vgui.Create("DButton", frame);
                        btn_browser:SetText("Open Login Page");
                        btn_browser:SetPos(10, 55);
                        btn_browser:SetSize(280, 25);
                        btn_browser:SetTextColor(THEME.text);
                        btn_browser.Paint = function(me, w, h)
                            draw.RoundedBox(4, 0, 0, w, h, me:IsHovered() and THEME.accent_hover or THEME.accent);
                        end
                        btn_browser.DoClick = function()
                            gui.OpenURL("https://" .. GetConVar("traj_marketplace_base_url"):GetString() .. "/auth/landing");
                        end

                        local lbl_step2 = vgui.Create("DLabel", frame);
                        lbl_step2:SetText("2. Paste your API Key below:");
                        lbl_step2:SetPos(10, 90);
                        lbl_step2:SetSize(280, 15);
                        lbl_step2:SetTextColor(THEME.text);

                        local entry_key = vgui.Create("DTextEntry", frame);
                        entry_key:SetPos(10, 110);
                        entry_key:SetSize(280, 25);
                        entry_key:SetPlaceholderText("Paste key here...");

                        local btn_confirm = vgui.Create("DButton", frame);
                        btn_confirm:SetText("Confirm & Login");
                        btn_confirm:SetPos(10, 145);
                        btn_confirm:SetSize(280, 30);
                        btn_confirm:SetTextColor(THEME.text);
                        btn_confirm.Paint = function(me, w, h)
                            draw.RoundedBox(4, 0, 0, w, h, me:IsHovered() and Color(46, 139, 87) or Color(60, 179, 113));
                        end
                        btn_confirm.DoClick = function()
                            local key = string.Trim(entry_key:GetValue());
                            if key ~= "" then
                                cookie.Set("projectile_api_key", key);
                                VerifyAuthKey(key);
                                frame:Close();
                            else
                                Derma_Message("Please paste the API Key first.", "Missing Key", "OK");
                            end
                        end
                    end
                end

                local saved_key = cookie.GetString("traj_api_key");
                if saved_key and saved_key ~= "" then
                    VerifyAuthKey(saved_key);
                else
                    UpdateLoginButton("logged_out");
                end
            
                LoadMarketplace();
            end
        },
        {
            name = "", -- Debug
            icon = "icon16/bug.png",
            vars = {
                { type = "header", label = "Visualization" },
                { type = "bool", cvar = "traj_debug_projectiles", label = "Draw Projectiles (Cheat)" },
                { type = "bool", cvar = "traj_debug_penetration", label = "Draw Penetration (Cheat)" },
                { type = "bool", cvar = "traj_debug_ricochet", label = "Draw Ricochet (Cheat)" },
                { type = "float", cvar = "traj_debug_duration", label = "Debug Draw Duration", min = 0.1, max = 10.0, decimals = 1 },
                { type = "color", cvar = "traj_debug_color", label = "Debug Color" },
                { type = "bool", cvar = "traj_debug_hud", label = "Show Debug HUD", client = true },
            }
        },
    };

    local function OpenConfigMenu()
        local frame = vgui.Create("DFrame");
        frame:SetSize(870, 925);
        frame:Center();
        frame:SetTitle(""); 
        frame:MakePopup();
        
        frame.Paint = function(s, w, h)
            draw.RoundedBox(6, 0, 0, w, h, THEME.bg_dark)
            draw.RoundedBoxEx(6, 0, 0, w, 25, THEME.header_bg, true, true, false, false)
            draw.SimpleText("ProjectileMod+ Configuration", "DermaDefaultBold", 10, 12, THEME.text, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
        
        local sheet = vgui.Create("DPropertySheet", frame);
        sheet:Dock(FILL);
        sheet:DockMargin(5, 5, 5, 5);

        local function RecursiveRefresh(pnl)
            if IsValid(pnl) and pnl.UpdateValue then pnl:UpdateValue(); end
            
            local children = pnl:GetChildren();
            for idx = 1, #children do
                local child = children[idx];
                if IsValid(child) then
                    RecursiveRefresh(child);
                end
            end
        end
        
        sheet.Paint = function(s, w, h)
            if (CurTime() - (s.LastUpdated or 0)) > 0.1 then
                RecursiveRefresh(s);
                s.LastUpdated = CurTime();
            end
         end

        sheet.OnActiveTabChanged = function(s, old, new)
            if not IsValid(new) then return end
            
            local panel = new:GetPanel();
            if panel and panel.DoBuild and not panel.HasBuilt then
                panel.DoBuild(panel);
                panel.HasBuilt = true;
            end

            RecursiveRefresh(panel);
        end
        
        for idx, tab_data in ipairs(menu_tabs) do
            local panel = vgui.Create("DPanel", sheet);
            panel:Dock(FILL);
            panel.Paint = function(s, w, h)
                draw.RoundedBox(4, 0, 0, w, h, Color(0,0,0,50));
            end

            local function BuildTab(pnl)
                if tab_data.custom_draw then
                    tab_data.custom_draw(pnl);
                else
                    local scroll = vgui.Create("DScrollPanel", pnl);
                    scroll:Dock(FILL);
                    scroll:DockPadding(10, 10, 10, 10);

                    for _, var_data in ipairs(tab_data.vars) do
                        CreateControl(scroll, var_data);
                    end
                end
            end

            if tab_data.lazy_load then
                panel.DoBuild = BuildTab;
            else
                BuildTab(panel);
                panel.HasBuilt = true;
            end

            sheet:AddSheet(tab_data.name, panel, tab_data.icon);
        end
        
        for k, v in pairs(sheet:GetItems()) do
            if v.Tab then
                v.Tab.Paint = function(s, w, h)
                    if s:IsActive() then
                        draw.RoundedBox(4, 0, 0, w, h, THEME.accent);
                    else
                        draw.RoundedBox(4, 0, 0, w, h, THEME.bg_lighter);
                    end
                end
                v.Tab:SetTextColor(THEME.text);
            end
        end
    end

    concommand.Add("traj_config", OpenConfigMenu);

    hook.Add("PopulateToolMenu", "TrajAddToSpawnMenu", function()
        spawnmenu.AddToolMenuOption("Utilities", "TrajSim", "TrajConfig", "Configuration", "", "", function(panel)
            panel:ClearControls();
            
            panel:Help("ProjectileMod+ Configuration");
            panel:Help("Configure weapon ballistics, penetration, ricochet, and more.");
            
            local btn = panel:Button("Open Config Menu");
            btn.DoClick = function()
                RunConsoleCommand("traj_config");
            end
        end);
    end);
end

print("[TrajSim] config loaded.");