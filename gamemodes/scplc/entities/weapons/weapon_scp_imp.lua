SWEP.Base = "weapon_scp_base"
SWEP.PrintName = "SCP-IMP"

SWEP.ViewModel = "models/weapons/c_zombieswep.mdl"
SWEP.HoldType = "normal"

SWEP.DisableDamageEvent = true
SWEP.ScoreOnDamage = true
SWEP.ScoreOnKill = true

-- Fireball (ЛКМ)
SWEP.FireballCooldown = 15.5
SWEP.FireballDamage = 35
SWEP.FireballSpeed = 18
SWEP.FireballBurnDuration = 3
SWEP.FireballBurnDamage = 3

-- Claw Attack (ПКМ)
SWEP.ClawCooldown = 2
SWEP.ClawDamage = 25
SWEP.ClawRange = 65

-- Leap Strike (Special)
SWEP.LeapCooldown = 30
SWEP.LeapRange = 650
SWEP.LeapDamage = 40
SWEP.LeapStunDuration = 1.5

-- Dash
SWEP.DashCooldown = 15
SWEP.DashSpeed = 500
SWEP.DashDuration = 0.3

-- Super Jump
SWEP.SuperJumpPower = 600
SWEP.SuperJumpGravity = 0.4
SWEP.SuperJumpDuration = 2

-- Jump settings
SWEP.JumpCooldown = 0.8
SWEP.MaxAirSpeed = 400

-- Wall Climb (доступно только после agility)
SWEP.WallClimbSpeed = 0.5
SWEP.WallClimbUpSpeed = 120

function SWEP:SetupDataTables()
	self:CallBaseClass( "SetupDataTables" )

	self:AddNetworkVar( "WallClimb", "Bool" )
	self:AddNetworkVar( "OnWall", "Bool" )
	self:AddNetworkVar( "Leaping", "Bool" )
	self:AddNetworkVar( "LeapTarget", "Vector" )
	self:AddNetworkVar( "NextJump", "Float" )
	self:AddNetworkVar( "Dashing", "Bool" )
	self:AddNetworkVar( "DashEnd", "Float" )
end

function SWEP:Initialize()
	self:SetHoldType( self.HoldType )
	self:InitializeLanguage( "SCPIMP" )
	self:InitializeHUD()
	
	-- Инициализация переменных
	if SERVER then
		self:SetWallClimb( false )
		self:SetOnWall( false )
		self:SetLeaping( false )
		self:SetDashing( false )
		self:SetNextJump( 0 )
		self:SetDashEnd( 0 )
		self:SetLeapTarget( Vector( 0, 0, 0 ) )
	end

	self.ActivityTranslate = {}
	self.ActivityTranslate[ACT_MP_STAND_IDLE] = ACT_HL2MP_IDLE_ZOMBIE
	self.ActivityTranslate[ACT_MP_WALK] = ACT_HL2MP_WALK_ZOMBIE_01
	self.ActivityTranslate[ACT_MP_RUN] = ACT_HL2MP_RUN_ZOMBIE
	self.ActivityTranslate[ACT_MP_CROUCH_IDLE] = ACT_HL2MP_IDLE_CROUCH_ZOMBIE
	self.ActivityTranslate[ACT_MP_CROUCHWALK] = ACT_HL2MP_WALK_CROUCH_ZOMBIE_01
	self.ActivityTranslate[ACT_MP_ATTACK_STAND_PRIMARYFIRE] = ACT_GMOD_GESTURE_RANGE_ZOMBIE
	self.ActivityTranslate[ACT_MP_ATTACK_CROUCH_PRIMARYFIRE] = ACT_GMOD_GESTURE_RANGE_ZOMBIE
	self.ActivityTranslate[ACT_MP_JUMP] = ACT_ZOMBIE_LEAPING
	self.ActivityTranslate[ACT_RANGE_ATTACK1] = ACT_GMOD_GESTURE_RANGE_ZOMBIE
end

function SWEP:Think()
	self:CallBaseClass( "Think" )
	
	if SERVER then
		self:HandleWallClimb()
		self:HandleLeap()
		self:HandleDash()
	end
end

function SWEP:Deploy()
	self:CallBaseClass( "Deploy" )
	
	if SERVER then
		self:SetWallClimb( false )
		self:SetOnWall( false )
	end
end

-- Вспомогательная функция для проверки огнеупорной защиты
local function HasFireProtection( ent )
	if !ent:IsPlayer() then return false end
	
	local vest_id = ent:GetVest()
	if !vest_id or vest_id <= 0 then return false end
	
	local vest_data = VEST.GetData( vest_id )
	if !vest_data or !vest_data.damage then return false end
	
	local fire_resist = vest_data.damage[DMG_BURN]
	if fire_resist and fire_resist <= 0.2 then
		return true
	end
	
	return false
end

--[[-------------------------------------------------------------------------
Primary Attack - Claw Attack
---------------------------------------------------------------------------]]
local claw_trace = {}
claw_trace.mask = MASK_SHOT
claw_trace.output = claw_trace

function SWEP:PrimaryAttack()
	if ROUND.preparing or ROUND.post then return end
	if self:GetLeaping() then return end

	local ct = CurTime()
	local owner = self:GetOwner()
	
	self:SetNextPrimaryFire( ct + self.ClawCooldown - self:GetUpgradeMod( "claw_cd", 0 ) )
	
	owner:SetAnimation( PLAYER_ATTACK1 )
	owner:EmitSound( "npc/zombie/claw_miss" .. math.random(1, 2) .. ".wav", 70, 110 )
	
	if SERVER then
		local shoot_pos = owner:GetShootPos()
		local aim_vec = owner:GetAimVector()
		
		claw_trace.start = shoot_pos
		claw_trace.endpos = shoot_pos + aim_vec * ( self.ClawRange + self:GetUpgradeMod( "claw_range", 0 ) )
		claw_trace.filter = owner
		
		util.TraceLine( claw_trace )
		
		local ent = claw_trace.Entity
		if IsValid( ent ) and ent:IsPlayer() and self:CanTargetPlayer( ent ) then
			local dmg = self.ClawDamage + self:GetUpgradeMod( "claw_damage", 0 )
			
			SuppressHostEvents( NULL )
			ent:TakeDamage( dmg, owner, owner )
			SuppressHostEvents( owner )
			
			-- Кровотечение от апгрейда
			if self:GetUpgradeMod( "claw_bleed" ) == true then
				ent:ApplyEffect( "bleeding", owner )
			end
			
			-- Поджигание от апгрейда (с проверкой fire костюма)
			if self:GetUpgradeMod( "claw_fire" ) == true then
				if !HasFireProtection( ent ) then
					local burn_dmg = self:GetUpgradeMod( "claw_fire_damage", 2 )
					local burn_dur = self:GetUpgradeMod( "claw_fire_duration", 3 )
					
					-- Используем единую систему Burn()
					ent:Burn( burn_dur, 50, owner, burn_dmg )
				end
			end
			
			owner:EmitSound( "npc/zombie/claw_strike" .. math.random(1, 3) .. ".wav", 75, 110 )
		end
	end
end

--[[-------------------------------------------------------------------------
Secondary Attack - Fireball
---------------------------------------------------------------------------]]
function SWEP:SecondaryAttack()
	if ROUND.preparing or ROUND.post then return end
	if self:GetLeaping() then return end

	local ct = CurTime()
	local owner = self:GetOwner()
	
	self:SetNextSecondaryFire( ct + self.FireballCooldown - self:GetUpgradeMod( "fireball_cd", 0 ) )

	if SERVER then
		local shoot_pos = owner:GetShootPos()
		local shoot_dir = owner:GetAimVector()
		
		local fireball = ents.Create( "slc_imp_fireball" )
		fireball:SetPos( shoot_pos + shoot_dir * 30 )
		fireball:SetAngles( shoot_dir:Angle() )
		fireball:SetOwner( owner )
		
		local speed_mod = self:GetUpgradeMod( "fireball_speed", 1 )
		local size_mod = self:GetUpgradeMod( "fireball_size", 1 )
		
		fireball:SetSpeed( self.FireballSpeed * speed_mod )
		fireball:SetSize( size_mod )
		fireball:SetBurnDuration( self.FireballBurnDuration + self:GetUpgradeMod( "burn_duration", 0 ) )
		fireball:SetBurnDamage( self.FireballBurnDamage + self:GetUpgradeMod( "burn_damage", 0 ) )
		-- fireball:SetDirectDamage( self.FireballDamage )
		
		fireball:Spawn()
		
		owner:EmitSound( "weapons/physcannon/energy_sing_flyby2.wav", 75, 120 )
	end
	
	owner:SetAnimation( PLAYER_ATTACK1 )
end

--[[-------------------------------------------------------------------------
Special Attack - Leap Strike / Dash
---------------------------------------------------------------------------]]
function SWEP:SpecialAttack()
	if CLIENT or ROUND.post then return end
	if self:GetLeaping() or self:GetDashing() then return end

	local owner = self:GetOwner()
	local ct = CurTime()
	
	local has_dash = self:GetUpgradeMod( "dash_enabled" ) == true
	
	if has_dash then
		local target = self:FindLeapTarget()
		
		if target then
			self:PerformLeap( target )
		else
			self:PerformDash()
		end
	else
		local target = self:FindLeapTarget()
		
		if !target then
			self:HUDNotify( "leap_no_target", 1, "buttons/button10.wav" )
			return
		end
		
		self:PerformLeap( target )
	end
end

function SWEP:PerformLeap( target )
	local owner = self:GetOwner()
	local ct = CurTime()
	
	self:SetNextSpecialAttack( ct + self.LeapCooldown - self:GetUpgradeMod( "leap_cd", 0 ) )
	
	local target_pos = target:GetPos() + Vector( 0, 0, 40 )
	self:SetLeapTarget( target_pos )
	self:SetLeaping( true )
	
	local owner_pos = owner:GetPos()
	local leap_dir = ( target_pos - owner_pos ):GetNormalized()
	local leap_dist = owner_pos:Distance( target_pos )
	local leap_time = leap_dist / 800
	
	owner:SetVelocity( leap_dir * 800 + Vector( 0, 0, 150 ) )
	owner:EmitSound( "npc/zombie/zombie_voice_idle" .. math.random(1, 14) .. ".wav", 75, 130 )
	
	self.LeapStartTime = ct
	self.LeapDuration = math.max( leap_time, 0.5 )
end

function SWEP:PerformDash()
	local owner = self:GetOwner()
	local ct = CurTime()
	
	self:SetNextSpecialAttack( ct + self.DashCooldown - self:GetUpgradeMod( "dash_cd", 0 ) )
	
	self:SetDashing( true )
	self:SetDashEnd( ct + self.DashDuration )
	
	-- Дэш в направлении взгляда (включая вертикальное направление)
	local dash_dir = owner:GetAimVector()
	dash_dir:Normalize()
	
	local dash_speed = self.DashSpeed * self:GetUpgradeMod( "dash_speed", 1 )
	
	owner:SetVelocity( dash_dir * dash_speed )
	owner:EmitSound( "physics/body/body_medium_impact_soft" .. math.random(1, 7) .. ".wav", 70, 150 )
end

function SWEP:FindLeapTarget()
	local owner = self:GetOwner()
	local owner_pos = owner:GetPos()
	local aim_vec = owner:GetAimVector()
	
	local max_range = self.LeapRange + self:GetUpgradeMod( "leap_range", 0 )
	local best_target = nil
	local best_score = -1
	
	for i, ply in ipairs( player.GetAll() ) do
		if !self:CanTargetPlayer( ply ) then continue end
		
		local target_pos = ply:GetPos()
		local dist = owner_pos:Distance( target_pos )
		
		if dist > max_range or dist < 150 then continue end
		
		local to_target = ( target_pos - owner_pos ):GetNormalized()
		local dot = aim_vec:Dot( to_target )
		
		if dot < 0.5 then continue end
		
		local trace = util.TraceLine( {
			start = owner_pos + Vector( 0, 0, 50 ),
			endpos = target_pos + Vector( 0, 0, 50 ),
			filter = owner,
			mask = MASK_SHOT,
		} )
		
		if trace.Entity != ply then continue end
		
		local score = dot * ( 1 - dist / max_range )
		
		if score > best_score then
			best_score = score
			best_target = ply
		end
	end
	
	return best_target
end

function SWEP:HandleLeap()
	if !self:GetLeaping() then return end
	
	local ct = CurTime()
	local owner = self:GetOwner()
	local owner_pos = owner:GetPos()
	
	for i, ply in ipairs( player.GetAll() ) do
		if !self:CanTargetPlayer( ply ) then continue end
		
		local dist = owner_pos:Distance( ply:GetPos() )
		if dist > 80 then continue end
		
		local dmg = self.LeapDamage + self:GetUpgradeMod( "leap_damage", 0 )
		
		SuppressHostEvents( NULL )
		ply:TakeDamage( dmg, owner, owner )
		SuppressHostEvents( owner )
		
		ply:PushSpeed( 0.3, 0.3, self.LeapStunDuration + self:GetUpgradeMod( "leap_stun", 0 ), "SLC_ImpLeapStun", 1 )
		
		owner:EmitSound( "npc/zombie/claw_strike" .. math.random(1, 3) .. ".wav", 80, 100 )
		
		self:SetLeaping( false )
		return
	end
	
	if ct > self.LeapStartTime + self.LeapDuration + 0.5 then
		self:SetLeaping( false )
	end
end

function SWEP:HandleDash()
	if !self:GetDashing() then return end
	
	local ct = CurTime()
	
	if ct > self:GetDashEnd() then
		self:SetDashing( false )
	end
end

--[[-------------------------------------------------------------------------
Reload - Wall Climb Toggle (доступно только после agility)
---------------------------------------------------------------------------]]
function SWEP:Reload()
	if self:GetLeaping() then return end
	
	if !self:HasUpgrade( "agility" ) then
		if SERVER then
			self:HUDNotify( "wall_climb_locked", 1, "buttons/button10.wav" )
		end
		return
	end
	
	self:SetWallClimb( !self:GetWallClimb() )
	
	if self:GetWallClimb() then
		self:HUDNotify( "wall_climb_on", 0.5 )
	else
		self:HUDNotify( "wall_climb_off", 0.5 )
	end
end

function SWEP:HandleWallClimb()
	local owner = self:GetOwner()
	
	if !self:GetWallClimb() then
		if self:GetOnWall() then
			self:SetOnWall( false )
			owner:PopSpeed( "SLC_ImpWallClimb", true )
		end
		return
	end
	
	local aim_vec = owner:GetAimVector()
	local forward = owner:GetForward()
	
	if aim_vec:Dot( forward ) < 0.3 then
		if self:GetOnWall() then
			self:SetOnWall( false )
			owner:PopSpeed( "SLC_ImpWallClimb", true )
		end
		return
	end
	
	local owner_pos = owner:GetPos()
	local trace = util.TraceLine( {
		start = owner_pos + Vector( 0, 0, 50 ),
		endpos = owner_pos + forward * 50 + Vector( 0, 0, 50 ),
		filter = owner,
		mask = MASK_SOLID_BRUSHONLY,
	} )
	
	if trace.Hit and !trace.HitSky and trace.Fraction < 0.8 then
		if !self:GetOnWall() then
			self:SetOnWall( true )
			owner:PushSpeed( self.WallClimbSpeed, self.WallClimbSpeed, -1, "SLC_ImpWallClimb" )
		end
		
		if owner:KeyDown( IN_FORWARD ) and ( owner:OnGround() or self:GetOnWall() ) then
			local wall_normal = trace.HitNormal
			local up = Vector( 0, 0, 1 )
			local climb_dir = wall_normal:Cross( wall_normal:Cross( up ) ):GetNormalized()
			
			local vel = owner:GetVelocity()
			vel.z = self.WallClimbUpSpeed * self:GetUpgradeMod( "climb_speed", 1 )
			owner:SetVelocity( climb_dir * 20 )
			owner:SetLocalVelocity( vel )
			
			owner:SetGravity( 0.3 )
		else
			owner:SetGravity( 1 )
		end
	else
		if self:GetOnWall() then
			self:SetOnWall( false )
			owner:PopSpeed( "SLC_ImpWallClimb", false )
			owner:SetGravity( 1 )
		end
	end
end

function SWEP:OnPlayerKilled( ply )
	AddRoundStat( "imp" )
end

function SWEP:OnUpgradeBought( name, active, group )
	if CLIENT and group then
		local skill = self.HUDObject:GetSkill( group )
		if skill then
			if istable( active ) then
				skill:SetMaterialOverride( active[1] )
			else
				skill:SetMaterialOverride( Material( active, "smooth" ) )
			end
		end
	end
	
	if SERVER then
		local owner = self:GetOwner()
		if !IsValid( owner ) then return end
		
		if name == "mobility1" or name == "mobility2" then
			local jump_mod = self:GetUpgradeMod( "jump_boost", 1 )
			local speed_mod = self:GetUpgradeMod( "speed_boost", 1 )
			
			local base_jump = 250
			local base_speed = 210
			
			owner:SetJumpPower( base_jump * jump_mod )
			
			if speed_mod != 1 then
				owner:SetBaseSpeed( base_speed * speed_mod, base_speed * speed_mod, 0.4 )
			end
		end
	end
end

--[[-------------------------------------------------------------------------
SCP Hooks
---------------------------------------------------------------------------]]
//lua_run ClearSCPHooks() EnableSCPHook("SCPIMP") TransmitSCPHooks()
SCPHook( "SCPIMP", "Move", function( ply, mv )
	if ply:SCPClass() != CLASSES.SCPIMP then return end
	
	local wep = ply:GetSCPWeapon()
	if !IsValid( wep ) then return end
	
	if SERVER and mv:KeyPressed( IN_JUMP ) and ply:OnGround() then
		local ct = CurTime()
		local next_jump = wep:GetNextJump()
		
		if next_jump > ct then
			mv:SetButtons( mv:GetButtons() - IN_JUMP )
			return
		end
		
		local jump_cd = wep.JumpCooldown - wep:GetUpgradeMod( "jump_cd", 0 )
		wep:SetNextJump( ct + jump_cd )
	end
end )

--[[-------------------------------------------------------------------------
Upgrade System
---------------------------------------------------------------------------]]
local icons = {}

if CLIENT then
	icons.fireball = GetMaterial( "slc/hud/scp/imp/fireball.png", "smooth" )
	icons.claw = GetMaterial( "slc/hud/scp/imp/claw.png", "smooth" )
	icons.claw_bleed = GetMaterial( "slc/hud/scp/imp/claw_bleed.png", "smooth" )
	icons.claw_fire = GetMaterial( "slc/hud/scp/imp/claw_fire.png", "smooth" )
	icons.leap = GetMaterial( "slc/hud/scp/imp/leap.png", "smooth" )
	icons.dash = GetMaterial( "slc/hud/scp/imp/dash.png", "smooth" )
	icons.mobility = GetMaterial( "slc/hud/scp/imp/mobility.png", "smooth" )
	icons.wall_climb = GetMaterial( "slc/hud/scp/imp/wall_climb.png", "smooth" )
end

DefineUpgradeSystem( "scpimp", {
	grid_x = 4,
	grid_y = 5,
	upgrades = {
		-- Fireball branch
		{ name = "fireball1", cost = 1, req = {}, reqany = false, pos = { 1, 1 },
			mod = { fireball_size = 1.2, burn_duration = 1 }, icon = icons.fireball, active = false },
		{ name = "fireball2", cost = 2, req = { "fireball1" }, reqany = false, pos = { 1, 2 },
			mod = { fireball_size = 1.5, burn_duration = 2, burn_damage = 2, fireball_cd = -0.5 }, icon = icons.fireball, active = false },
		
		-- Claw branch - базовый
		{ name = "claw1", cost = 0, req = {}, reqany = false, pos = { 2, 1 },
			mod = { claw_damage = 5, claw_range = 10 }, icon = icons.claw, active = false },
		
		-- Claw РАЗВЕТВЛЕНИЕ (как у SCP-058 shot)
		{ name = "claw_bleed1", cost = 0, req = { "claw1" }, reqany = false, block = { "claw_fire1" }, pos = { 1.7, 2 },
			mod = { claw_damage = 10, claw_bleed = true, claw_cd = -0.2 }, icon = icons.claw_bleed, active = "slc/hud/scp/imp/claw_bleed.png", group = "claw" },
		{ name = "claw_bleed2", cost = 0, req = { "claw_bleed1" }, reqany = false, pos = { 1.7, 3 },
			mod = { claw_damage = 20, claw_range = 20, claw_cd = -0.4 }, icon = icons.claw_bleed, active = false },
		
		{ name = "claw_fire1", cost = 0, req = { "claw1" }, reqany = false, block = { "claw_bleed1" }, pos = { 2.3, 2 },
			mod = { claw_damage = 3, claw_fire = true, claw_fire_damage = 3, claw_fire_duration = 4 }, icon = icons.claw_fire, active = "slc/hud/scp/imp/claw_fire.png", group = "claw" },
		{ name = "claw_fire2", cost = 0, req = { "claw_fire1" }, reqany = false, pos = { 2.3, 3 },
			mod = { claw_damage = 5, claw_fire_damage = 1, claw_fire_duration = 2, claw_cd = -0.3 }, icon = icons.claw_fire, active = false },
		
		-- Leap branch
		{ name = "leap1", cost = 1, req = {}, reqany = false, pos = { 3, 1 },
			mod = { leap_range = 150, leap_damage = 10 }, icon = icons.leap, active = false },
		{ name = "leap2", cost = 2, req = { "leap1" }, reqany = false, pos = { 3, 2 },
			mod = { dash_enabled = true, leap_range = 300, leap_damage = 20, leap_stun = 0.5, leap_cd = -1 }, icon = icons.dash, active = "slc/hud/scp/imp/dash.png", group = "leap" },
		
		-- Mobility branch
		{ name = "mobility1", cost = 1, req = {}, reqany = false, pos = { 4, 1 },
			mod = { jump_boost = 1.15, jump_cd = -0.1 }, icon = icons.mobility, active = false },
		{ name = "mobility2", cost = 1, req = { "mobility1" }, reqany = false, pos = { 4, 2 },
			mod = { jump_boost = 1.35, speed_boost = 1.1, jump_cd = -0.2, climb_speed = 1.2, dash_speed = 1 }, icon = icons.mobility, active = false },
		
		-- Agility - улучшает dash и разблокирует wall climb
		{ name = "agility", cost = 2, req = { "leap2", "mobility2" }, reqany = false, pos = { 3.5, 3 },
			mod = { leap_cd = -1.5, dash_cd = -1, fireball_cd = -0.3, claw_cd = -0.3, jump_cd = -0.3, max_air_speed = 1.3, dash_speed = 1.2 }, 
			icon = icons.dash, active = false },
		
		{ name = "outside_buff", cost = 1, req = {}, reqany = false, pos = { 4, 5 }, mod = {}, active = false },
	},
	rewards = {
		{ 80, 1 },
		{ 160, 1 },
		{ 250, 1 },
		{ 350, 1 },
		{ 500, 1 },
		{ 650, 1 },
		{ 850, 1 },
		{ 1050, 1 },
	}
}, SWEP )

--[[-------------------------------------------------------------------------
SCP HUD
---------------------------------------------------------------------------]]
if CLIENT then
	local hud = SCPHUDObject( "SCPIMP", SWEP )
	hud:AddCommonSkills()

	hud:AddSkill( "claw" )
		:SetButton( "attack" )
		:SetMaterial( "slc/hud/scp/imp/claw.png", "smooth" )
		:SetCooldownFunction( "GetNextPrimaryFire" )

	hud:AddSkill( "fireball" )
		:SetButton( "attack2" )
		:SetMaterial( "slc/hud/scp/imp/fireball.png", "smooth" )
		:SetCooldownFunction( "GetNextSecondaryFire" )

	hud:AddSkill( "leap" )
		:SetButton( "scp_special" )
		:SetMaterial( "slc/hud/scp/imp/leap.png", "smooth" )
		:SetCooldownFunction( "GetNextSpecialAttack" )
		:SetActiveFunction( function( swep )
			return !swep:GetLeaping() and !swep:GetDashing()
		end )
		:SetParser( function( swep, lang )
			if swep:GetUpgradeMod( "dash_enabled" ) == true then
				return lang.skills.leap_or_dash or "LEAP / DASH"
			else
				return lang.skills.leap or "LEAP"
			end
		end )

	hud:AddSkill( "wall_climb" )
		:SetOffset( 0.5 )
		:SetButton( "reload" )
		:SetMaterial( "slc/hud/scp/imp/wall_climb.png", "smooth" )
		:SetVisibleFunction( function( swep )
			return swep:HasUpgrade( "agility" )
		end )
		:SetActiveFunction( "GetWallClimb" )
		:SetTextFunction( function( swep )
			return swep:GetOnWall() and "ON WALL" or nil
		end )
end

--[[-------------------------------------------------------------------------
Sounds
---------------------------------------------------------------------------]]
sound.Add{
	name = "SCPImp.Fireball",
	volume = 0.8,
	level = 75,
	pitch = { 110, 130 },
	sound = "weapons/physcannon/energy_sing_flyby2.wav",
	channel = CHAN_WEAPON,
}

sound.Add{
	name = "SCPImp.Claw",
	volume = 0.7,
	level = 70,
	pitch = { 100, 120 },
	sound = "npc/zombie/claw_miss1.wav",
	channel = CHAN_WEAPON,
}

sound.Add{
	name = "SCPImp.Leap",
	volume = 0.8,
	level = 80,
	pitch = { 120, 140 },
	sound = "npc/zombie/zombie_voice_idle1.wav",
	channel = CHAN_VOICE,
}