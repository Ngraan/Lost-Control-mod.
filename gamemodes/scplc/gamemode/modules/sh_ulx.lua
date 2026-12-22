if !ulx or !ULib then 
	print( "# > ULX or ULib not found" )
	return
end

local ULX_CAT = " SCP: Lost Control"

/*if SERVER then
	/*ULib.ucl.registerAccess( "slc spectatescp", ULib.ACCESS_OPERATOR, "Allows player to bypass anti-ghosting system and let them spectate SCPs", ULX_CAT )
	ULib.ucl.registerAccess( "slc spectateinfo", ULib.ACCESS_OPERATOR, "Allows player to details about player they are currently spectating", ULX_CAT )
	ULib.ucl.registerAccess( "slc skipintro", ULib.ACCESS_OPERATOR, "Allows player to skip info screen at the start of the round", ULX_CAT )
	ULib.ucl.registerAccess( "slc afkdontkick", ULib.ACCESS_ADMIN, "Don't kick players with this access if they are AFK", ULX_CAT )*/

	/*hook.Add( "SLCCanSpectateSCP", "SLCBaseULX", function( ply )
		if ULib.ucl.query( ply, "slc spectatescp" ) then
			return true
		end
	end )
end*/

SLCAuth.AddLibrary( "ulx", "ULX", {
	CheckAccess = function( ply, access )
		return ULib.ucl.query( ply, access )
	end,
	RegisterAccess = function( name, help )
		if CLIENT then return end

		ULib.ucl.registerAccess( name, ULib.ACCESS_ADMIN, help, ULX_CAT )
	end,
} )

function InitializeSCPULX()
	local class_names = {}
	local support_groups = { "random" }
	for group_name, group in pairs( GetClassGroups() ) do
		if group_name != "SUPPORT" then
			for k, class in pairs( group ) do
				table.insert( class_names, k )
			end
		else
			for sup_name, sup_group in pairs( group ) do
				table.insert( support_groups, sup_name )

				for k, class in pairs( sup_group ) do
					table.insert( class_names, k )
				end
			end
		end
	end

	function ulx.forcespawn( ply, plyt, class_n, silent )
		if !class_n or !ROUND.active then
			ULib.tsayError( ply, "Round is not active!", true )
			return
		end
		
		if !plyt:GetActive() then
			ULib.tsayError( ply, "Player "..plyt:Nick().." is inactive! Force spawn failed", true )
			return
		end

		local class
		local spawn

		for group_name, group in pairs( GetClassGroups() ) do
			if group_name != "SUPPORT" then
				local _, grspwn = GetClassGroup( group_name )
				for k, c in pairs( group ) do
					if k == class_n then
						class = c
						spawn = grspwn
						break
					end
				end
			else
				for sup_group_name, sup_group in pairs( group ) do
					local _, grspwn = GetSupportGroup( sup_group_name )
					for k, c in pairs( sup_group ) do
						if k == class_n then
							class = c
							spawn = grspwn
							break
						end
					end
				end
			end

			if class then
				break
			end
		end

		if !class or !spawn then return end

		local pos = class.spawn or table.Random( spawn )

		while istable( pos ) do
			pos = pos[SLCRandom( #pos )]
		end

		plyt:SetupPlayer( class, pos, true )

		if silent then
			ulx.fancyLogAdmin( ply, true, "#A force spawned #T as #s", plyt, class.name )
		else
			ulx.fancyLogAdmin( ply, "#A force spawned #T as #s", plyt, class.name )
		end
	end

	local forcespawn = ulx.command( ULX_CAT, "ulx force_spawn", ulx.forcespawn, "!forcespawn" )
	forcespawn:addParam{ type = ULib.cmds.PlayerArg }
	forcespawn:addParam{ type = ULib.cmds.StringArg, hint = "class name", completes = class_names, ULib.cmds.takeRestOfLine }
	forcespawn:addParam{ type = ULib.cmds.BoolArg, invisible = true }
	forcespawn:setOpposite( "ulx silent force_spawn", { nil, nil, nil, true }, "!sforcespawn" )
	forcespawn:defaultAccess( ULib.ACCESS_SUPERADMIN )
	forcespawn:help( "Sets player to specific class and spawns him" )

	-- function ulx.adminroom( ply, plyt, silent )
	-- 	if !ROUND.active then
	-- 		ULib.tsayError( ply, "Round is not active!", true )
	-- 		return
	-- 	end

	-- 	if plyt:Alive() and plyt:SCPTeam() != TEAM_SPEC then
	-- 		ULib.tsayError( ply, "Player is alive! Use !bring while being in admin room instead", true )
	-- 		return
	-- 	end

	-- 	plyt:SetupPlayer( GetClassData( CLASSES.SIGMAD ), ADMIN_ROOM, true )
	-- 	plyt:StripWeapon( "weapon_sigma_fists" )
	-- 	plyt:StripWeapon( "item_slc_access_chip" )

	-- 	ulx.fancyLogAdmin( ply, true, "#A spawned #T in admin room", plyt )
	-- end

	-- local adminroom = ulx.command( ULX_CAT, "ulx adminroom", ulx.adminroom, "!adminroom" )
	-- adminroom:addParam{ type = ULib.cmds.PlayerArg }
	-- adminroom:defaultAccess( ULib.ACCESS_ADMIN )
	-- adminroom:help( "Spawns player as class D and teleports into admin room" )

	function ulx.forcetpadmin( ply, target, admin_tp, silent )
		if !ROUND.active then
			ULib.tsayError( ply, "Round is not active!", true )
			return
		end

		-- Спавним/телепортируем целевого игрока
		if target:Alive() and target:SCPTeam() != TEAM_SPEC then
			-- Если игрок жив - просто телепортируем
			target:SetPos( ADMIN_ROOM )
		else
			-- Если мертв или в спектаторах - спавним как D-класс
			if !target:GetActive() then
				ULib.tsayError( ply, "Player "..target:Nick().." is inactive! Force spawn failed", true )
				return
			end
			
			target:SetupPlayer( GetClassData( CLASSES.CLASSD ), ADMIN_ROOM, true )
			target:StripWeapon( "weapon_sigma_fists" )
			target:StripWeapon( "item_slc_access_chip" )
		end

		-- Телепортируем админа если указан
		if IsValid( admin_tp ) then
			if admin_tp:Alive() then
				admin_tp:SetPos( ADMIN_ROOM )
				
				if silent then
					ulx.fancyLogAdmin( ply, true, "#A teleported #T and #s to admin room", target, admin_tp:Nick() )
				else
					ulx.fancyLogAdmin( ply, "#A teleported #T and #s to admin room", target, admin_tp:Nick() )
				end
			else
				if silent then
					ulx.fancyLogAdmin( ply, true, "#A teleported #T to admin room. #s is not alive!", target, admin_tp:Nick() )
				else
					ulx.fancyLogAdmin( ply, "#A teleported #T to admin room. #s is not alive!", target, admin_tp:Nick() )
				end
			end
		else
			if silent then
				ulx.fancyLogAdmin( ply, true, "#A force teleported #T to admin room", target )
			else
				ulx.fancyLogAdmin( ply, "#A force teleported #T to admin room", target )
			end
		end
	end

	local forcetpadmin = ulx.command( ULX_CAT, "ulx force_tp_admin", ulx.forcetpadmin, "!forcetpadmin" )
	forcetpadmin:addParam{ type = ULib.cmds.PlayerArg, hint = "Target player" }
	forcetpadmin:addParam{ type = ULib.cmds.PlayerArg, hint = "Admin to TP (optional)", ULib.cmds.optional }
	forcetpadmin:addParam{ type = ULib.cmds.BoolArg, invisible = true }
	forcetpadmin:setOpposite( "ulx silent force_tp_admin", { nil, nil, nil, true }, "!sforcetpadmin" )
	forcetpadmin:defaultAccess( ULib.ACCESS_ADMIN )
	forcetpadmin:help( "Force teleports player to admin room (spawns as Class D if dead) and optionally teleports admin too" )

	function ulx.spawnsupport( ply, name, silent )
		if SpawnSupport( name ) then
			if silent then
				ulx.fancyLogAdmin( ply, true, "#A spawned support #s", name )
			else
				ulx.fancyLogAdmin( ply, "#A spawned support #s", name )
			end
		else
			ULib.tsayError( ply, "Failed to spawn support '"..name.."'!", true )
		end
	end

	local spawnsupport = ulx.command( ULX_CAT, "ulx spawn_support", ulx.spawnsupport, "!spawnsupport" )
	spawnsupport:addParam{ type = ULib.cmds.StringArg, hint = "Support name (or random)", completes = support_groups }
	spawnsupport:addParam{ type = ULib.cmds.BoolArg, invisible = true }
	spawnsupport:setOpposite( "ulx silent spawn_support", { nil, nil, true } )
	spawnsupport:defaultAccess( ULib.ACCESS_SUPERADMIN )
	spawnsupport:help( "Spawns support" )

	function ulx.slcxp( ply, plyt, xp, silent )
		if !isnumber( xp ) then return end

		plyt:AddXP( xp, "cmd" )

		if silent then
			ulx.fancyLogAdmin( ply, true, "#A gave #T #i experience", plyt, xp )
		else
			ulx.fancyLogAdmin( ply, "#A gave #T #i experience", plyt, xp )
		end
	end

	local slcxp = ulx.command( ULX_CAT, "ulx xp", ulx.slcxp, "!xp" )
	slcxp:addParam{ type = ULib.cmds.PlayerArg }
	slcxp:addParam{ type = ULib.cmds.NumArg, hint = "XP" }
	slcxp:addParam{ type = ULib.cmds.BoolArg, invisible = true }
	slcxp:setOpposite( "ulx silent xp", { nil, nil, nil, true }, "!sxp" )
	slcxp:defaultAccess( ULib.ACCESS_SUPERADMIN )
	slcxp:help( "Gives XP to specified player" )

	function ulx.level( ply, plyt, lvl, silent )
		if !isnumber( lvl ) then return end

		for k, v in pairs( plyt ) do
			v:AddLevel( lvl )
		end

		if silent then
			ulx.fancyLogAdmin( ply, true, "#A gave #T #i level(s)", plyt, lvl )
		else
			ulx.fancyLogAdmin( ply, "#A gave #T #i level(s)", plyt, lvl )
		end
	end

	local level = ulx.command( ULX_CAT, "ulx level", ulx.level, "!level" )
	level:addParam{ type = ULib.cmds.PlayersArg }
	level:addParam{ type = ULib.cmds.NumArg, hint = "Level" }
	level:addParam{ type = ULib.cmds.BoolArg, invisible = true }
	level:setOpposite( "ulx silent level", { nil, nil, nil, true }, "!slevel" )
	level:defaultAccess( ULib.ACCESS_SUPERADMIN )
	level:help( "Gives level to specified player" )

	function ulx.destroygatea( ply, silent )
		ExplodeGateA()

		if silent then
			ulx.fancyLogAdmin( ply, true, "#A triggered Gate A destroy" )
		else
			ulx.fancyLogAdmin( ply, "#A triggered Gate A destroy" )
		end
	end

	function ulx.prestige( ply, plyt, lvl, silent )
		if !isnumber( lvl ) then return end

		for k, v in pairs( plyt ) do
			v:AddPrestigePoints( lvl )
		end

		if silent then
			ulx.fancyLogAdmin( ply, true, "#A gave #T #i prestige(s)", plyt, lvl )
		else
			ulx.fancyLogAdmin( ply, "#A gave #T #i prestige(s)", plyt, lvl )
		end
	end

	local prestige = ulx.command( ULX_CAT, "ulx prestige", ulx.prestige, "!prestige" )
	prestige:addParam{ type = ULib.cmds.PlayersArg }
	prestige:addParam{ type = ULib.cmds.NumArg, hint = "Prestige" }
	prestige:addParam{ type = ULib.cmds.BoolArg, invisible = true }
	prestige:setOpposite( "ulx silent prestige", { nil, nil, nil, true }, "!sprestige" )
	prestige:defaultAccess( ULib.ACCESS_SUPERADMIN )
	prestige:help( "Gives prestige to specified player" )

	local destroygatea = ulx.command( ULX_CAT, "ulx destroy_gate_a", ulx.destroygatea, "!destroygatea" )
	destroygatea:addParam{ type = ULib.cmds.BoolArg, invisible = true }
	destroygatea:setOpposite( "ulx silent destroy_gate_a", { nil, true }, "!sdestroygatea" )
	destroygatea:defaultAccess( ULib.ACCESS_ADMIN )
	destroygatea:help( "Destroys Gate A" )

	function ulx.restartround( ply, silent )
		RestartRound()
		if silent then
			ulx.fancyLogAdmin( ply, true, "#A restarted round" )
		else
			ulx.fancyLogAdmin( ply, "#A restarted round" )
		end
	end

	local restartround = ulx.command( ULX_CAT, "ulx restart_round", ulx.restartround, "!restart" )
	restartround:addParam{ type = ULib.cmds.BoolArg, invisible = true }
	restartround:setOpposite( "ulx silent restart_round", { nil, true }, "!srestart" )
	restartround:defaultAccess( ULib.ACCESS_SUPERADMIN )
	restartround:help( "Restarts round" )

	function ulx.spawnchip( ply, chip, silent )
		chip = tostring( chip )

		local ent = CreateChip( chip )
		if IsValid( ent ) then
			ent:SetPos( ply:GetEyeTrace().HitPos )
			ent:Spawn()

			if silent then
				ulx.fancyLogAdmin( ply, true, "#A spawned #s chip", chip )
			else
				ulx.fancyLogAdmin( ply, "#A spawned #s chip", chip )
			end
		else
			ULib.tsayError( ply, "Unknown chip name '"..chip.."'!", true )
		end
	end

	local spawnchip = ulx.command( ULX_CAT, "ulx spawn_chip", ulx.spawnchip, "!chip" )
	spawnchip:addParam{ type = ULib.cmds.StringArg, hint = "Chip name", completes = ACC_REGISTRY.CHIPS_ID }
	spawnchip:addParam{ type = ULib.cmds.BoolArg, invisible = true }
	spawnchip:setOpposite( "ulx silent spawn_chip", { nil, nil, true } )
	spawnchip:defaultAccess( ULib.ACCESS_SUPERADMIN )
	spawnchip:help( "Spawns chip" )

	function ulx.spawnvest( ply, vest, silent )
		vest = tostring( vest )

		local vest_id = VEST.GetID( vest )
		if vest_id == 0 then
			ULib.tsayError( ply, "Unknown vest name '"..vest.."'!", true )
			return
		end

		local ent = VEST.Create( vest_id, ply:GetEyeTrace().HitPos )
		if IsValid( ent ) then
			if silent then
				ulx.fancyLogAdmin( ply, true, "#A spawned #s vest", vest )
			else
				ulx.fancyLogAdmin( ply, "#A spawned #s vest", vest )
			end
		else
			ULib.tsayError( ply, "Failed to spawn vest '"..vest.."'!", true )
		end
	end

	local spawnvest = ulx.command( ULX_CAT, "ulx spawn_vest", ulx.spawnvest, "!vest" )
	spawnvest:addParam{ type = ULib.cmds.StringArg, hint = "Vest name", completes = VEST.vid }
	spawnvest:addParam{ type = ULib.cmds.BoolArg, invisible = true }
	spawnvest:setOpposite( "ulx silent spawn_vest", { nil, nil, true } )
	spawnvest:defaultAccess( ULib.ACCESS_SUPERADMIN )
	spawnvest:help( "Spawns vest" )

	function ulx.spawnfuse( ply, lvl, silent )
		local ent = ents.Create( "item_slc_fuse" )
		if IsValid( ent ) then
			ent:SetPos( ply:GetEyeTrace().HitPos )
			ent:Spawn()
			ent:SetRating( lvl )

			if silent then
				ulx.fancyLogAdmin( ply, true, "#A spawned #s A fuse", lvl )
			else
				ulx.fancyLogAdmin( ply, "#A spawned #s A fuse", lvl )
			end
		else
			ULib.tsayError( ply, "Unknown chip rating!", true )
		end
	end

	local spawnfuse = ulx.command( ULX_CAT, "ulx spawn_fuse", ulx.spawnfuse, "!fuse" )
	spawnfuse:addParam{ type = ULib.cmds.NumArg, hint = "Fuse rating" }
	spawnfuse:addParam{ type = ULib.cmds.BoolArg, invisible = true }
	spawnfuse:setOpposite( "ulx silent spawn_fuse", { nil, nil, true } )
	spawnfuse:defaultAccess( ULib.ACCESS_SUPERADMIN )
	spawnfuse:help( "Spawns fuse" )


	function ulx.spawncwweapon( ply, loadout, silent )
		loadout = tostring( loadout )

		local weapon_class, ammo = GetLoadoutWeapon( loadout, false )
		
		if !weapon_class then
			ULib.tsayError( ply, "Unknown loadout '"..loadout.."' or loadout is empty!", true )
			return
		end

		local wep = ents.Create( weapon_class )
		if IsValid( wep ) then
			wep:SetPos( ply:GetEyeTrace().HitPos )
			wep:Spawn()

			if silent then
				ulx.fancyLogAdmin( ply, true, "#A spawned #s from loadout #s", weapon_class, loadout )
			else
				ulx.fancyLogAdmin( ply, "#A spawned #s from loadout #s", weapon_class, loadout )
			end
		else
			ULib.tsayError( ply, "Failed to spawn weapon '"..weapon_class.."'!", true )
		end
	end

	local loadout_list = {}
	timer.Simple( 1, function()
		for name, _ in pairs( SLC_LOADOUTS ) do
			table.insert( loadout_list, name )
		end
	end )

	local spawncwweapon = ulx.command( ULX_CAT, "ulx spawn_cw_weapon", ulx.spawncwweapon, "!cwweapon" )
	spawncwweapon:addParam{ type = ULib.cmds.StringArg, hint = "Loadout name", completes = loadout_list }
	spawncwweapon:addParam{ type = ULib.cmds.BoolArg, invisible = true }
	spawncwweapon:setOpposite( "ulx silent spawn_cw_weapon", { nil, nil, true } )
	spawncwweapon:defaultAccess( ULib.ACCESS_SUPERADMIN )
	spawncwweapon:help( "Spawns random weapon from specified loadout" )

	local gamemode_weapons = {}
	timer.Simple( 0.5, function()
		local weapons_list = weapons.GetList()
		for _, wep in pairs( weapons_list ) do
			local class = wep.ClassName
			-- Проверяем что это оружие из геймода (начинается с определенных префиксов)
			if string.StartWith( class, "weapon_scp_" ) or 
			string.StartWith( class, "item_slc_" ) or
			string.StartWith( class, "weapon_slc_" ) or
			string.StartWith( class, "tool_slc_" ) then
				table.insert( gamemode_weapons, class )
			end
		end
		table.sort( gamemode_weapons )
	end )

	function ulx.spawngamemodeitems( ply, item_class, silent )
		item_class = tostring( item_class )

		-- Проверяем существует ли такое оружие
		if !weapons.Get( item_class ) then
			ULib.tsayError( ply, "Unknown weapon class '"..item_class.."'!", true )
			return
		end

		local item = ents.Create( item_class )
		if IsValid( item ) then
			item:SetPos( ply:GetEyeTrace().HitPos )
			item:Spawn()

			if silent then
				ulx.fancyLogAdmin( ply, true, "#A spawned gamemode item #s", item_class )
			else
				ulx.fancyLogAdmin( ply, "#A spawned gamemode item #s", item_class )
			end
		else
			ULib.tsayError( ply, "Failed to spawn item '"..item_class.."'!", true )
		end
	end

	local spawngamemodeitems = ulx.command( ULX_CAT, "ulx spawn_gamemode_item", ulx.spawngamemodeitems, "!gmitem" )
	spawngamemodeitems:addParam{ type = ULib.cmds.StringArg, hint = "Item class", completes = gamemode_weapons }
	spawngamemodeitems:addParam{ type = ULib.cmds.BoolArg, invisible = true }
	spawngamemodeitems:setOpposite( "ulx silent spawn_gamemode_item", { nil, nil, true } )
	spawngamemodeitems:defaultAccess( ULib.ACCESS_SUPERADMIN )
	spawngamemodeitems:help( "Spawns gamemode weapons and items" )

	local gamemode_entities = {}
	timer.Simple( 0.5, function()
		for class, _ in pairs( scripted_ents.GetList() ) do
			-- Проверяем что это entity из геймода
			if string.StartWith( class, "slc_" ) or 
			string.StartWith( class, "scp_" ) or
			string.StartWith( class, "item_slc_" ) then
				table.insert( gamemode_entities, class )
			end
		end
		table.sort( gamemode_entities )
	end )

	function ulx.spawngamemodeentity( ply, entity_class, silent )
		entity_class = tostring( entity_class )

		-- Проверяем существует ли такая entity
		if !scripted_ents.Get( entity_class ) then
			ULib.tsayError( ply, "Unknown entity class '"..entity_class.."'!", true )
			return
		end

		local entity = ents.Create( entity_class )
		if IsValid( entity ) then
			entity:SetPos( ply:GetEyeTrace().HitPos )
			entity:Spawn()

			if silent then
				ulx.fancyLogAdmin( ply, true, "#A spawned gamemode entity #s", entity_class )
			else
				ulx.fancyLogAdmin( ply, "#A spawned gamemode entity #s", entity_class )
			end
		else
			ULib.tsayError( ply, "Failed to spawn entity '"..entity_class.."'!", true )
		end
	end

	local spawngamemodeentity = ulx.command( ULX_CAT, "ulx spawn_gamemode_entity", ulx.spawngamemodeentity, "!gmentity" )
	spawngamemodeentity:addParam{ type = ULib.cmds.StringArg, hint = "Entity class", completes = gamemode_entities }
	spawngamemodeentity:addParam{ type = ULib.cmds.BoolArg, invisible = true }
	spawngamemodeentity:setOpposite( "ulx silent spawn_gamemode_entity", { nil, nil, true } )
	spawngamemodeentity:defaultAccess( ULib.ACCESS_SUPERADMIN )
	spawngamemodeentity:help( "Spawns gamemode entities" )


	function ulx.setafk( ply, target )
		target:MakeAFK()
		ulx.fancyLogAdmin( ply, "#A marked #T as AFK", target )
	end

	local setafk = ulx.command( ULX_CAT, "ulx set_afk", ulx.setafk, "!setafk" )
	setafk:addParam{ type = ULib.cmds.PlayerArg, hint = "Target" }
	setafk:defaultAccess( ULib.ACCESS_OPERATOR )
	setafk:help( "Marks player as AFK" )

	local function rem_info( ply, target, type, silent )
		if silent then
			ulx.fancyLogAdmin( ply, true, "#A removed #T data: #s", target, type )
		else
			ulx.fancyLogAdmin( ply, "#A removed #T data: #s", target, type )
		end
	end

	function ulx.removedata( ply, target, atype, silent )
		if atype == "level" then
			target:SetSCPLevel( 0 )

			rem_info( ply, target, atype, silent )
		elseif atype == "xp" then
			target:Set_SCPExp( 0 )
			target:SetSCPData( "xp", 0 )

			rem_info( ply, target, atype, silent )
		elseif atype == "class_points" then
			target:SetClassPoints( 0 )

			rem_info( ply, target, atype, silent )
		elseif atype == "prestige" then
			target:SetPrestigeLevel( 0 )
			target:SetSCPData( "prestige_level", 0 )
			target:SetPrestigePoints( 0 )
			target.PlayerInfo:Set( "prestige_classes", {} )

			rem_info( ply, target, atype, silent )
		elseif atype == "owned_classes" then
			target.PlayerInfo:Set( "unlocked_classes", {} )

			rem_info( ply, target, atype, silent )
		elseif atype == "all" then
			target:SetSCPLevel( 0 )
			target:Set_SCPExp( 0 )
			target:SetSCPData( "xp", 0 )
			target:SetClassPoints( 0 )
			target.PlayerInfo:Set( "unlocked_classes", {} )
			target:SetPrestigeLevel( 0 )
			target:SetSCPData( "prestige_level", 0 )
			target:SetPrestigePoints( 0 )
			target.PlayerInfo:Set( "prestige_classes", {} )

			rem_info( ply, target, atype, silent )
		else
			ULib.tsayError( ply, "Unknown type '"..tostring( atype ).."'!", true )
		end
	end

	local removedata = ulx.command( ULX_CAT, "ulx remove_data", ulx.removedata )
	removedata:addParam{ type = ULib.cmds.PlayerArg, hint = "Target" }
	removedata:addParam{ type = ULib.cmds.StringArg, hint = "Type", completes = { "level", "xp", "class_points", "prestige", "owned_classes", "all" } }
	removedata:addParam{ type = ULib.cmds.BoolArg, invisible = true }
	removedata:setOpposite( "ulx silent remove_data", { nil, nil, nil, true } )
	removedata:defaultAccess( ULib.ACCESS_SUPERADMIN )
	removedata:help( "Removes player data" )

	function ulx.punish( ply, target )
		if !target:Alive() then return end

		target:SetFrags( 0 )

		target:ForceSuicideQueue()
		target:Kill()

		ulx.fancyLogAdmin( ply, "#A punished #T", target )
	end

	local punish = ulx.command( ULX_CAT, "ulx punish", ulx.punish, "!punish" )
	punish:addParam{ type = ULib.cmds.PlayerArg, hint = "Target" }
	punish:defaultAccess( ULib.ACCESS_ADMIN )
	punish:help( "Punish player" )

	function ulx.punishid( ply, id )
		local target
		if string.match( id, "^%d+$" ) then
			target = player.GetBySteamID64( id )
		else
			target = player.GetBySteamID( id )
		end

		if !IsValid( target ) or !target:Alive() then return end
		
		target:SetFrags( 0 )

		target:ForceSuicideQueue()
		target:Kill()

		ulx.fancyLogAdmin( ply, "#A punished #T", target )
	end

	local punishid = ulx.command( ULX_CAT, "ulx punishid", ulx.punishid, "!punishid" )
	punishid:addParam{ type=ULib.cmds.StringArg, hint="steamid" }
	punishid:defaultAccess( ULib.ACCESS_ADMIN )
	punishid:help( "Punish player (SteamID)" )

	function ulx.xslay( ply, target )
		if !target:Alive() then return end

		target:SkipNextSuicide()
		target:Kill()

		ulx.fancyLogAdmin( ply, "#A xslayed #T", target )
	end

	local xslay = ulx.command( ULX_CAT, "ulx xslay", ulx.xslay, "!xslay" )
	xslay:addParam{ type = ULib.cmds.PlayerArg, hint = "Target" }
	xslay:defaultAccess( ULib.ACCESS_ADMIN )
	xslay:help( "Slay player skipping low priority queue" )

	function ulx.spawnd( ply, target )
		if !ROUND.active then
			ULib.tsayError( ply, "Round is not active!", true )
			return
		end
		
		if !target:GetActive() then
			ULib.tsayError( ply, "Player "..target:Nick().." is inactive! Force spawn failed", true )
			return
		end

		if target:Alive() or !target:IsValidSpectator() then
			ULib.tsayError( ply, "Player "..target:Nick().." is already alive! Force spawn failed", true )
			return
		end

		target:SetupPlayer( GetClassData( CLASSES.CLASSD ), ply:GetPos(), true )
		ulx.fancyLogAdmin( ply, "#A spawned #T as Class D", target )
	end

	local spawnd = ulx.command( ULX_CAT, "ulx spawnd", ulx.spawnd, "!spawnd" )
	spawnd:addParam{ type = ULib.cmds.PlayerArg, hint = "Target" }
	spawnd:defaultAccess( ULib.ACCESS_ADMIN )
	spawnd:help( "Slay player skipping low priority queue" )
end

hook.Add( "SetupForceSCP", "ULXForceSCP", function()
	function ulx.forcescp( plyc, plyt, scp, silent )
		if !scp or !ROUND.active then
			ULib.tsayError( plyc, "Round is not active!", true )
			return
		end

		if !plyt:GetActive() then
			ULib.tsayError( plyc, "Player "..plyt:GetName().." is inactive! Force spawn failed", true )
			return
		end

		local scp_obj = GetSCP( scp )
		if scp_obj then
			scp_obj:SetupPlayer( plyt, true )

			if silent then
				ulx.fancyLogAdmin( plyc, true, "#A force spawned #T as #s", plyt, scp )
			else
				ulx.fancyLogAdmin( plyc, "#A force spawned #T as #s", plyt, scp )
			end
		else
			ULib.tsayError( plyc, "Invalid SCP "..scp.."!", true )
		end
	end

	local forcescp = ulx.command( ULX_CAT, "ulx force_scp", ulx.forcescp, "!forcescp" )
	forcescp:addParam{ type = ULib.cmds.PlayerArg }
	forcescp:addParam{ type = ULib.cmds.StringArg, hint = "SCP name", completes = SCPS, ULib.cmds.takeRestOfLine }
	forcescp:addParam{ type = ULib.cmds.BoolArg, invisible = true }
	forcescp:setOpposite( "ulx silent force_scp", { nil, nil, nil, true }, "!sforcescp" )
	forcescp:defaultAccess( ULib.ACCESS_SUPERADMIN )
	forcescp:help( "Sets player to specific SCP and spawns him" )
end )

timer.Simple( 0, function()
	InitializeSCPULX()
	hook.Run( "SetupForceSCP" )

	hook.Run( "UCLChanged" )
end )

-- Добавьте этот код в функцию InitializeSCPULX() в файле sh_ulx.lua

-- ==================== КОМАНДА ВЫДАЧИ ПРЕМИУМА ====================
function ulx.givepremium( ply, target, days, silent )
	if !isnumber( days ) or days <= 0 then
		ULib.tsayError( ply, "Invalid number of days!", true )
		return
	end

	-- Устанавливаем премиум на указанное количество дней
	local expire_time = os.time() + (days * 86400) -- 86400 секунд в дне
	target:SetPremium( expire_time )

	if silent then
		ulx.fancyLogAdmin( ply, true, "#A gave #T premium for #i days", target, days )
	else
		ulx.fancyLogAdmin( ply, "#A gave #T premium for #i days", target, days )
	end
end

local givepremium = ulx.command( ULX_CAT, "ulx give_premium", ulx.givepremium, "!givepremium" )
givepremium:addParam{ type = ULib.cmds.PlayerArg, hint = "Target" }
givepremium:addParam{ type = ULib.cmds.NumArg, hint = "Days" }
givepremium:addParam{ type = ULib.cmds.BoolArg, invisible = true }
givepremium:setOpposite( "ulx silent give_premium", { nil, nil, nil, true }, "!sgivepremium" )
givepremium:defaultAccess( ULib.ACCESS_SUPERADMIN )
givepremium:help( "Gives premium to player for specified number of days" )

-- ==================== КОМАНДА УДАЛЕНИЯ ПРЕМИУМА ====================
function ulx.removepremium( ply, target, silent )
	target:SetPremium( 0 )

	if silent then
		ulx.fancyLogAdmin( ply, true, "#A removed premium from #T", target )
	else
		ulx.fancyLogAdmin( ply, "#A removed premium from #T", target )
	end
end

local removepremium = ulx.command( ULX_CAT, "ulx remove_premium", ulx.removepremium, "!removepremium" )
removepremium:addParam{ type = ULib.cmds.PlayerArg, hint = "Target" }
removepremium:addParam{ type = ULib.cmds.BoolArg, invisible = true }
removepremium:setOpposite( "ulx silent remove_premium", { nil, nil, true }, "!sremovepremium" )
removepremium:defaultAccess( ULib.ACCESS_SUPERADMIN )
removepremium:help( "Removes premium from player" )

-- ==================== СИСТЕМА КАСТОМНЫХ БЕЙДЖЕЙ ====================
-- Инициализируем таблицу для хранения кастомных бейджей
if !SLC_CUSTOM_BADGES then
	SLC_CUSTOM_BADGES = {}
end

-- Функция для создания/обновления бейджа
function ulx.createbadge( ply, badge_name, r, g, b, sorting, silent )
	if !badge_name or badge_name == "" then
		ULib.tsayError( ply, "Badge name cannot be empty!", true )
		return
	end

	-- Проверяем корректность цвета
	r = math.Clamp( tonumber( r ) or 255, 0, 255 )
	g = math.Clamp( tonumber( g ) or 255, 0, 255 )
	b = math.Clamp( tonumber( b ) or 255, 0, 255 )
	sorting = tonumber( sorting ) or 50

	-- Создаем бейдж
	SLC_CUSTOM_BADGES[badge_name] = {
		color = Color( r, g, b ),
		sorting = sorting,
		players = {}
	}

	-- Сохраняем в файл
	file.Write( "slc_custom_badges.txt", util.TableToJSON( SLC_CUSTOM_BADGES ) )

	-- Отправляем клиентам
	net.Start( "SLCCustomBadge" )
		net.WriteString( "create" )
		net.WriteString( badge_name )
		net.WriteUInt( r, 8 )
		net.WriteUInt( g, 8 )
		net.WriteUInt( b, 8 )
		net.WriteInt( sorting, 16 )
	net.Broadcast()

	if silent then
		ulx.fancyLogAdmin( ply, true, "#A created badge '#s' (RGB: #i,#i,#i, Sort: #i)", badge_name, r, g, b, sorting )
	else
		ulx.fancyLogAdmin( ply, "#A created badge '#s' (RGB: #i,#i,#i, Sort: #i)", badge_name, r, g, b, sorting )
	end
end

local createbadge = ulx.command( ULX_CAT, "ulx create_badge", ulx.createbadge, "!createbadge" )
createbadge:addParam{ type = ULib.cmds.StringArg, hint = "Badge name" }
createbadge:addParam{ type = ULib.cmds.NumArg, hint = "Red (0-255)" }
createbadge:addParam{ type = ULib.cmds.NumArg, hint = "Green (0-255)" }
createbadge:addParam{ type = ULib.cmds.NumArg, hint = "Blue (0-255)" }
createbadge:addParam{ type = ULib.cmds.NumArg, hint = "Sorting priority" }
createbadge:addParam{ type = ULib.cmds.BoolArg, invisible = true }
createbadge:setOpposite( "ulx silent create_badge", { nil, nil, nil, nil, nil, true } )
createbadge:defaultAccess( ULib.ACCESS_SUPERADMIN )
createbadge:help( "Creates a custom badge with specified name, color (RGB) and sorting priority" )

-- Функция для выдачи бейджа игроку
function ulx.givebadge( ply, target, badge_name, silent )
	if !SLC_CUSTOM_BADGES[badge_name] then
		ULib.tsayError( ply, "Badge '"..badge_name.."' doesn't exist!", true )
		return
	end

	local sid64 = target:SteamID64()
	
	-- Добавляем игрока в список
	if !table.HasValue( SLC_CUSTOM_BADGES[badge_name].players, sid64 ) then
		table.insert( SLC_CUSTOM_BADGES[badge_name].players, sid64 )
		
		-- Сохраняем
		file.Write( "slc_custom_badges.txt", util.TableToJSON( SLC_CUSTOM_BADGES ) )
		
		-- Отправляем клиентам
		net.Start( "SLCCustomBadge" )
			net.WriteString( "give" )
			net.WriteString( badge_name )
			net.WriteString( sid64 )
		net.Broadcast()

		if silent then
			ulx.fancyLogAdmin( ply, true, "#A gave badge '#s' to #T", badge_name, target )
		else
			ulx.fancyLogAdmin( ply, "#A gave badge '#s' to #T", badge_name, target )
		end
	else
		ULib.tsayError( ply, target:Nick().." already has this badge!", true )
	end
end

local badge_list = {}
timer.Simple( 0.5, function()
	for name, _ in pairs( SLC_CUSTOM_BADGES ) do
		table.insert( badge_list, name )
	end
end )

local givebadge = ulx.command( ULX_CAT, "ulx give_badge", ulx.givebadge, "!givebadge" )
givebadge:addParam{ type = ULib.cmds.PlayerArg, hint = "Target" }
givebadge:addParam{ type = ULib.cmds.StringArg, hint = "Badge name", completes = badge_list }
givebadge:addParam{ type = ULib.cmds.BoolArg, invisible = true }
givebadge:setOpposite( "ulx silent give_badge", { nil, nil, true }, "!sgivebadge" )
givebadge:defaultAccess( ULib.ACCESS_ADMIN )
givebadge:help( "Gives custom badge to player" )

-- Функция для удаления бейджа у игрока
function ulx.removebadge( ply, target, badge_name, silent )
	if !SLC_CUSTOM_BADGES[badge_name] then
		ULib.tsayError( ply, "Badge '"..badge_name.."' doesn't exist!", true )
		return
	end

	local sid64 = target:SteamID64()
	
	for i, id in ipairs( SLC_CUSTOM_BADGES[badge_name].players ) do
		if id == sid64 then
			table.remove( SLC_CUSTOM_BADGES[badge_name].players, i )
			
			-- Сохраняем
			file.Write( "slc_custom_badges.txt", util.TableToJSON( SLC_CUSTOM_BADGES ) )
			
			-- Отправляем клиентам
			net.Start( "SLCCustomBadge" )
				net.WriteString( "remove" )
				net.WriteString( badge_name )
				net.WriteString( sid64 )
			net.Broadcast()

			if silent then
				ulx.fancyLogAdmin( ply, true, "#A removed badge '#s' from #T", badge_name, target )
			else
				ulx.fancyLogAdmin( ply, "#A removed badge '#s' from #T", badge_name, target )
			end
			return
		end
	end

	ULib.tsayError( ply, target:Nick().." doesn't have this badge!", true )
end

local removebadge = ulx.command( ULX_CAT, "ulx remove_badge", ulx.removebadge, "!removebadge" )
removebadge:addParam{ type = ULib.cmds.PlayerArg, hint = "Target" }
removebadge:addParam{ type = ULib.cmds.StringArg, hint = "Badge name", completes = badge_list }
removebadge:addParam{ type = ULib.cmds.BoolArg, invisible = true }
removebadge:setOpposite( "ulx silent remove_badge", { nil, nil, true }, "!sremovebadge" )
removebadge:defaultAccess( ULib.ACCESS_ADMIN )
removebadge:help( "Removes custom badge from player" )

-- Функция для удаления бейджа полностью
function ulx.deletebadge( ply, badge_name, silent )
	if !SLC_CUSTOM_BADGES[badge_name] then
		ULib.tsayError( ply, "Badge '"..badge_name.."' doesn't exist!", true )
		return
	end

	SLC_CUSTOM_BADGES[badge_name] = nil
	
	-- Сохраняем
	file.Write( "slc_custom_badges.txt", util.TableToJSON( SLC_CUSTOM_BADGES ) )
	
	-- Отправляем клиентам
	net.Start( "SLCCustomBadge" )
		net.WriteString( "delete" )
		net.WriteString( badge_name )
	net.Broadcast()

	if silent then
		ulx.fancyLogAdmin( ply, true, "#A deleted badge '#s'", badge_name )
	else
		ulx.fancyLogAdmin( ply, "#A deleted badge '#s'", badge_name )
	end

	-- Обновляем список для автокомплита
	badge_list = {}
	for name, _ in pairs( SLC_CUSTOM_BADGES ) do
		table.insert( badge_list, name )
	end
end

local deletebadge = ulx.command( ULX_CAT, "ulx delete_badge", ulx.deletebadge, "!deletebadge" )
deletebadge:addParam{ type = ULib.cmds.StringArg, hint = "Badge name", completes = badge_list }
deletebadge:addParam{ type = ULib.cmds.BoolArg, invisible = true }
deletebadge:setOpposite( "ulx silent delete_badge", { nil, true } )
deletebadge:defaultAccess( ULib.ACCESS_SUPERADMIN )
deletebadge:help( "Deletes custom badge completely" )

-- ==================== ЗАГРУЗКА БЕЙДЖЕЙ ПРИ СТАРТЕ ====================
if SERVER then
	util.AddNetworkString( "SLCCustomBadge" )
	
	-- Загружаем сохраненные бейджи
	if file.Exists( "slc_custom_badges.txt", "DATA" ) then
		local data = file.Read( "slc_custom_badges.txt", "DATA" )
		local tbl = util.JSONToTable( data )
		if tbl then
			SLC_CUSTOM_BADGES = tbl
			print( "[SLC] Loaded "..table.Count( SLC_CUSTOM_BADGES ).." custom badges" )
		end
	end
	
	-- Отправляем все бейджи новым игрокам
	hook.Add( "PlayerInitialSpawn", "SLCCustomBadges", function( ply )
		timer.Simple( 1, function()
			if !IsValid( ply ) then return end
			
			for badge_name, data in pairs( SLC_CUSTOM_BADGES ) do
				net.Start( "SLCCustomBadge" )
					net.WriteString( "create" )
					net.WriteString( badge_name )
					net.WriteUInt( data.color.r, 8 )
					net.WriteUInt( data.color.g, 8 )
					net.WriteUInt( data.color.b, 8 )
					net.WriteInt( data.sorting, 16 )
				net.Send( ply )
				
				-- Отправляем список игроков с этим бейджем
				for _, sid64 in ipairs( data.players ) do
					net.Start( "SLCCustomBadge" )
						net.WriteString( "give" )
						net.WriteString( badge_name )
						net.WriteString( sid64 )
					net.Send( ply )
				end
			end
		end )
	end )
end