SWEP.Base = "weapon_scp_base"
SWEP.PrintName = "SCP-PINKY"

SWEP.HoldType = "normal"

SWEP.DisableDamageEvent = true
SWEP.ScoreOnDamage = true

-- Gore Attack параметры
SWEP.GoreCooldown = 1.5
SWEP.GoreDamage = 20
SWEP.GoreRange = 80

-- Charge параметры
SWEP.ChargeCooldown = 50
SWEP.ChargeDamage = 10
SWEP.ChargeSpeed = 600
SWEP.ChargeDuration = 1.2
SWEP.ChargeStunDuration = 1

-- Armor параметры
SWEP.ArmorFrontReduction = 0.75

-- Rage параметры
SWEP.RageThreshold = 0.3
SWEP.RageSpeedBonus = 1.2
SWEP.RageDamageBonus = 1.15

local STATE_NONE = 0
local STATE_CHARGING = 1
local STATE_STUNNED = 2

function SWEP:SetupDataTables()
	self:CallBaseClass( "SetupDataTables" )
	
	self:AddNetworkVar( "Charging", "Bool" )
	self:AddNetworkVar( "ChargeStart", "Float" )
	self:AddNetworkVar( "State", "Int" )
	self:AddNetworkVar( "RageActive", "Bool" )
end

function SWEP:Initialize()
	self:SetHoldType( self.HoldType )
	self:InitializeLanguage( "SCPXXXX" )
	self:InitializeHUD()

	self.ActivityTranslate = {}
	self.ActivityTranslate[ACT_MP_STAND_IDLE] = ACT_HL2MP_IDLE_ZOMBIE
	self.ActivityTranslate[ACT_MP_WALK] = ACT_HL2MP_RUN_ZOMBIE_FAST
	self.ActivityTranslate[ACT_MP_RUN] = ACT_HL2MP_RUN_ZOMBIE_FAST
	self.ActivityTranslate[ACT_MP_CROUCH_IDLE] = ACT_HL2MP_IDLE_CROUCH_ZOMBIE
	self.ActivityTranslate[ACT_MP_CROUCHWALK] = ACT_HL2MP_WALK_CROUCH_ZOMBIE_01
	self.ActivityTranslate[ACT_MP_ATTACK_STAND_PRIMARYFIRE] = ACT_GMOD_GESTURE_RANGE_ZOMBIE
	self.ActivityTranslate[ACT_MP_ATTACK_CROUCH_PRIMARYFIRE] = ACT_GMOD_GESTURE_RANGE_ZOMBIE
	self.ActivityTranslate[ACT_MP_JUMP] = ACT_ZOMBIE_LEAPING
	self.ActivityTranslate[ACT_RANGE_ATTACK1] = ACT_GMOD_GESTURE_RANGE_ZOMBIE
	
	self.EntityCache = {}
end

SWEP.NextRageCheck = 0
function SWEP:Think()
	self:CallBaseClass( "Think" )
	
	if CLIENT then return end
	
	local owner = self:GetOwner()
	if !IsValid( owner ) then return end
	
	local ct = CurTime()
	
	if self.NextRageCheck < ct then
		self.NextRageCheck = ct + 1
		
		local hp_percent = owner:Health() / owner:GetMaxHealth()
		local should_rage = hp_percent <= self.RageThreshold
		
		if should_rage and !self:GetRageActive() then
			self:SetRageActive( true )
			
			local rage_speed = self:GetUpgradeMod( "rage_speed", self.RageSpeedBonus )
			owner:PushSpeed( rage_speed, rage_speed, -1, "SCPXXXX_Rage" )
			owner:EmitSound( "SCPXXXX.Rage" )
			
			if self:HasUpgrade( "berserker" ) then
				owner:AddTimer( "SCPXXXX_BerserkerHeal", 2, 0, function()
					if !IsValid( self ) or !self:GetRageActive() then return end
					owner:AddHealth( 5 )
				end )
			end
			
		elseif !should_rage and self:GetRageActive() then
			self:SetRageActive( false )
			if owner.PopSpeed then
				owner:PopSpeed( "SCPXXXX_Rage" )
			end
		end
	end
	
	if self:GetCharging() then
		self:ChargeThink()
	end
end

local gore_trace = {}
gore_trace.mins = Vector( -8, -8, -8 )
gore_trace.maxs = Vector( 8, 8, 8 )
gore_trace.mask = MASK_SHOT
gore_trace.output = gore_trace

function SWEP:PrimaryAttack()
	if CLIENT or ROUND.preparing or ROUND.post then return end
	if self:GetState() != STATE_NONE then return end
	
	local owner = self:GetOwner()
	if !IsValid( owner ) then return end
	
	local ct = CurTime()
	self:SetNextPrimaryFire( ct + self.GoreCooldown * self:GetUpgradeMod( "gore_cd", 1 ) )
	
	owner:SetAnimation( PLAYER_ATTACK1 )
	owner:EmitSound( "SCPXXXX.Miss" )
	
	local dmg = self.GoreDamage * self:GetUpgradeMod( "gore_dmg", 1 )
	local range = self.GoreRange * self:GetUpgradeMod( "gore_range", 1 )
	
	if self:GetRageActive() then
		dmg = dmg * self:GetUpgradeMod( "rage_dmg", self.RageDamageBonus )
	end
	
	gore_trace.start = owner:GetShootPos()
	gore_trace.endpos = gore_trace.start + owner:GetAimVector() * range
	gore_trace.filter = owner
	
	owner:LagCompensation( true )
	util.TraceHull( gore_trace )
	owner:LagCompensation( false )
	
	if gore_trace.HitWorld then
		owner:EmitSound( "SCPXXXX.WallHit" )
		return
	end
	
	local ent = gore_trace.Entity
	if IsValid( ent ) then
		if ent:IsPlayer() and self:CanTargetPlayer( ent ) then
			local dmginfo = DamageInfo()
			dmginfo:SetDamage( dmg )
			dmginfo:SetAttacker( owner )
			dmginfo:SetInflictor( self )
			dmginfo:SetDamageType( DMG_SLASH )
			
			ent:TakeDamageInfo( dmginfo )
			
			if self:HasUpgrade( "bleed" ) then
				ent:ApplyEffect( "bleeding", 2, owner )
			end
			owner:EmitSound( "SCPXXXX.Gore" )
		elseif !ent:IsPlayer() then
			self:SCPDamageEvent( ent, 50 )
		end
	end
end

function SWEP:SpecialAttack()
    if CLIENT or ROUND.preparing or ROUND.post then return end

    local owner = self:GetOwner()
    if !IsValid( owner ) then return end
    if !owner:IsOnGround() or self:GetState() != STATE_NONE then return end

    local ct = CurTime()

    self._EndedCharge = false

    self:SetState( STATE_CHARGING )
    self:SetCharging( true )
    self:SetChargeStart( ct )
    self:SetNextSpecialAttack( ct + self.ChargeCooldown * self:GetUpgradeMod( "charge_cd", 1 ) )
    
    local charge_speed = self.ChargeSpeed * self:GetUpgradeMod( "charge_speed", 1 )
    local charge_dur = self.ChargeDuration * self:GetUpgradeMod( "charge_dur", 1 )

    owner:EmitSound( "SCPXXXX.Charge" )
    owner:PushSpeed( 2.5, 2.5, charge_dur, "SCPXXXX_ChargeBoost" )

    self.EntityCache = {}
    self.FullSpeed = false

    controller.Start( owner, "scpxxxx_charge" )

    owner:AddTimer( "SCPXXXX_ChargeEnd", charge_dur, 1, function()
        if !IsValid( self ) then return end
        self:EndCharge( false )
    end )
end

local charge_offset = Vector( 0, 0, 48 )
local charge_trace = {}
charge_trace.mins = Vector( -12, -12, -32 )
charge_trace.maxs = Vector( 12, 12, 32 )
charge_trace.mask = bit.bor( CONTENTS_HITBOX, CONTENTS_MONSTER, CONTENTS_SOLID, CONTENTS_PLAYERCLIP )
charge_trace.output = charge_trace

local breach_trace = {}
breach_trace.mins = Vector( -12, -12, -32 )
breach_trace.maxs = Vector( 12, 12, 32 )
breach_trace.mask = bit.bor( CONTENTS_HITBOX, CONTENTS_MONSTER, CONTENTS_MOVEABLE, CONTENTS_GRATE, CONTENTS_WINDOW, CONTENTS_SOLID, CONTENTS_PLAYERCLIP, CONTENTS_MONSTERCLIP )
breach_trace.output = breach_trace

local breach_offset = Vector( 0, 0, 48 )
local class_whitelist = { prop_ragdoll = true }

function SWEP:ChargeThink()
    local owner = self:GetOwner()
    if !IsValid( owner ) or !self:GetCharging() then return end
    
    local start = owner:GetPos() + charge_offset
    local ang = owner:GetAngles()
    ang.p = 0
    ang.r = 0
    
    charge_trace.start = start
    charge_trace.endpos = start + ang:Forward() * 50
    charge_trace.filter = owner
    
    owner:LagCompensation( true )
    util.TraceHull( charge_trace )
    owner:LagCompensation( false )
    
    if charge_trace.Hit and charge_trace.HitNormal and charge_trace.HitNormal.z < 0.5 then
        local ent = charge_trace.Entity
        
        if IsValid( ent ) and ent:IsPlayer() then
            self:ChargeHitPlayer( ent )
        elseif !IsValid( ent ) or !ent:IsPlayer() then
            if self:HasUpgrade( "unstoppable" ) then
                owner:EmitSound( "SCPXXXX.WallBreak" )
                
                local effectdata = EffectData()
                effectdata:SetOrigin( charge_trace.HitPos )
                effectdata:SetNormal( charge_trace.HitNormal )
                util.Effect( "cball_explode", effectdata )
                
                if IsValid( ent ) and ent:GetClass():find( "prop" ) then
                    ent:TakeDamage( 500, owner, self )
                end
            else
                self:EndCharge( true )
            end
        end
    end
    
    if self:HasUpgrade( "unstoppable" ) then
        local owner_pos = owner:GetPos()
        local start_door = owner_pos + breach_offset
        local ang_door = owner:GetAngles()
        ang_door.p = 0
        ang_door.r = 0
        
        breach_trace.start = start_door
        breach_trace.endpos = start_door + ang_door:Forward() * 25
        breach_trace.filter = owner
        
        owner:LagCompensation( true )
        util.TraceHull( breach_trace )
        owner:LagCompensation( false )
    
        if breach_trace.Hit and breach_trace.HitNormal.z < 0.5 then
            local ent = breach_trace.Entity
            if !IsValid( ent ) then return end
            if self.EntityCache[ent] then return end 
        
            self.EntityCache[ent] = true
        
            local door_ent = ent
            if door_ent:GetClass() == "prop_dynamic" then
                door_ent = door_ent:GetParent()
            end
            
            local class = door_ent:GetClass()
            if class_whitelist[class] then return end
            
            if (class != "func_door" and class != "func_door_rotating") or IsDoorDestroyed( door_ent ) then 
                self.EntityCache[ent] = nil 
                return
            end
        
            if !DestroyDoor( door_ent, owner:GetAngles() ) then
                self.EntityCache[ent] = nil
            end
        end
    end

    local charge_dmg = self.ChargeDamage * self:GetUpgradeMod( "charge_dmg", 1 )
    
    if self:GetRageActive() then
        charge_dmg = charge_dmg * self:GetUpgradeMod( "rage_dmg", self.RageDamageBonus )
    end
    
    for _, ply in ipairs( FindInCylinder( owner:GetPos(), 70, -50, 50, nil, nil, player.GetAll() ) ) do
        if ply == owner or !self:CanTargetPlayer( ply ) then continue end
        if self.EntityCache[ply] then continue end
        
        self:ChargeHitPlayer( ply, charge_dmg )
    end
end

function SWEP:ChargeHitPlayer( ply, dmg )
    if !IsValid( ply ) then return end
    
    self.EntityCache[ply] = true
    
    local owner = self:GetOwner()
    local push_dir = ( ply:GetPos() - owner:GetPos() ):GetNormalized()
    push_dir.z = 0.5
    
    local dmginfo = DamageInfo()
    dmginfo:SetAttacker( owner )
    dmginfo:SetInflictor( self )
    
    if self.FullSpeed then
        dmginfo:SetDamageType( DMG_CRUSH )
        dmginfo:SetDamage( dmg or self.ChargeDamage * 1.0 )
    else
        dmginfo:SetDamageType( DMG_CLUB )
        dmginfo:SetDamage( ( dmg or self.ChargeDamage ) * 0.5 )
    end
    
    ply:TakeDamageInfo( dmginfo )
    ply:SetVelocity( push_dir * 400 )

	owner:EmitSound( "physics/flesh/flesh_impact_hard" .. math.random(1, 5) .. ".wav", 90, 100 )

    if !ply:Alive() and IsValid( ply._RagEntity ) and IsValid( ply._RagEntity:GetPhysicsObject() ) then
        ply._RagEntity:GetPhysicsObject():SetVelocity( push_dir * 3000 )
    end
	
	if IsValid( owner ) then
		self:EndCharge( true )
	end
end

function SWEP:EndCharge( stunned )
    if self._EndedCharge then return end
    self._EndedCharge = true

    local owner = self:GetOwner()
    
    if IsValid( owner ) then
        self:SetCharging( false )
        controller.Stop( owner )

        if owner.PopSpeed then
            owner:PopSpeed( "SCPXXXX_ChargeBoost" )
        end
    end
    
    if stunned and IsValid( owner ) then
        local ct = CurTime()
        local stun_dur = self.ChargeStunDuration
        
        self:SetState( STATE_STUNNED )
        self:SetNextPrimaryFire( ct + stun_dur )
        
        owner:EmitSound( "SCPXXXX.WallHit" )
        util.ScreenShake( owner:GetPos(), 10, 40, 2, 800, true )
        
        if owner.DisableControls then
            owner:DisableControls( "scpxxxx_stun", CAMERA_MASK )
        end

        if owner.PushSpeed then
            owner:PushSpeed( 0.1, 0.1, stun_dur, "SCPXXXX_Stun" )
        end
        
        owner:AddTimer( "SCPXXXX_StunEnd", stun_dur, 1, function()
            if !IsValid( self ) or !IsValid( owner ) then return end
            self:SetState( STATE_NONE )
            
            if owner.StopDisableControls then
                owner:StopDisableControls( "scpxxxx_stun" )
            end
            
            if owner.PopSpeed then
                owner:PopSpeed( "SCPXXXX_Stun" )
            end
            
            local new_cd = self.ChargeCooldown * self:GetUpgradeMod( "charge_cd", 1 )
            if self:GetNextSpecialAttack() < CurTime() + new_cd then
                self:SetNextSpecialAttack( CurTime() + new_cd )
            end
        end )
    else
        self:SetState( STATE_NONE )
    end
end

function SWEP:Holster()
    local owner = self:GetOwner()
    if IsValid( owner ) then
        if owner.PopSpeed then
            owner:PopSpeed( "SCPXXXX_ChargeBoost" )
            owner:PopSpeed( "SCPXXXX_Stun" )
            owner:PopSpeed( "SCPXXXX_Rage" )
        end
        
        if owner.StopDisableControls then
            owner:StopDisableControls( "scpxxxx_stun" )
        end
        
        if controller and controller.Stop then
            controller.Stop( owner )
        end
    end
    
    return self:CallBaseClass( "Holster" )
end

function SWEP:OnPlayerKilled( ply )
	AddRoundStat( "xxxx" )
end

--[[-------------------------------------------------------------------------
SCP Hooks
---------------------------------------------------------------------------]]
//lua_run ClearSCPHooks() EnableSCPHook("SCPXXXX") TransmitSCPHooks()

SCPHook( "SCPXXXX", "EntityTakeDamage", function( target, dmg )
	if !IsValid( target ) or !target:IsPlayer() or target:SCPClass() != CLASSES.SCPXXXX then return end
	
	local attacker = dmg:GetAttacker()
	if !IsValid( attacker ) or dmg:IsDamageType( DMG_DIRECT ) or dmg:IsDamageType( DMG_FALL ) then return end
	
	local wep = target:GetSCPWeapon()
	if !IsValid( wep ) then return end
	
	local attack_dir = ( attacker:GetPos() - target:GetPos() ):GetNormalized()
	local forward = target:GetForward()
	local dot = attack_dir:Dot( forward )
	
	if dot < -0.3 then
		local reduction = wep:GetUpgradeMod( "armor_front", wep.ArmorFrontReduction )
		dmg:ScaleDamage( 1 - reduction )
	end
end )

SCPHook( "SCPXXXX", "CalcMainActivity", function( ply, vel )
	if ply:SCPClass() != CLASSES.SCPXXXX then return end
	
	local wep = ply:GetSCPWeapon()
	if !IsValid( wep ) then return end
	
	if wep:GetState() == STATE_CHARGING then
		return ACT_HL2MP_RUN, -1
	elseif wep:GetState() == STATE_STUNNED then
		return ACT_INVALID, ply:LookupSequence( "stun" )
	end
end )

SCPHook( "SCPXXXX", "SLCMovementAnimSpeed", function( ply, vel, speed, len, movement )
	if ply:SCPClass() != CLASSES.SCPXXXX or !controller.IsEnabled( ply ) then return end
	return 1 + math.Clamp( len - 160, 0, 300 ) / 400, true
end )

SCPHook( "SCPXXXX", "SLCPlayerFootstep", function( ply, foot, snd )
	if ply:SCPClass() != CLASSES.SCPXXXX then return end
	ply:EmitSound( "SCPXXXX.Step" )
	return true
end )

SCPHook( "SCPXXXX", "SLCFootstepParams", function( ply, st, vel, crouch )
	if ply:SCPClass() != CLASSES.SCPXXXX then return end
	
	local units = controller.IsEnabled( ply ) and 75 or 50
	local len = vel:Length()
	
	if len > 125 then
		units = units + len / 5
	end
	
	return units
end )

--[[-------------------------------------------------------------------------
Charge Controller
---------------------------------------------------------------------------]]
controller.Register( "scpxxxx_charge", {
	StartCommand = function( self, ply, cmd )
		if !self.Angle then
			self.Angle = cmd:GetViewAngles()
		end
		
		local ang = cmd:GetViewAngles()
		local diff = ang - self.Angle
		diff:Normalize()
		
		local abs_diff = math.sqrt( diff.y * diff.y + diff.p * diff.p )
		local max_diff = 15 * FrameTime()
		
		if abs_diff > max_diff then
			diff:Div( abs_diff / max_diff, max_diff )
		end
		
		self.Angle:Add( diff )
		cmd:SetViewAngles( self.Angle )
		cmd:ClearButtons()
		cmd:ClearMovement()
	end,
	Move = function( self, ply, mv )
		local wep = ply:GetSCPWeapon()
		if !IsValid( wep ) then return end
		
		if !self.Speed then
			self.Speed = 0
		end
		
		local max_speed = wep.ChargeSpeed * wep:GetUpgradeMod( "charge_speed", 1 )
		local charging = wep:GetCharging()
		
		if charging and self.Speed < max_speed then
			self.Speed = self.Speed + 350 * FrameTime()
			
			if self.Speed >= max_speed then
				self.Speed = max_speed
				wep.FullSpeed = true
			end
		elseif !charging then
			self.Speed = self.Speed - 400 * FrameTime()
			
			if self.Speed <= 0 then
				self.Speed = 0
				self:Stop()
			end
		end
		
		local ang = mv:GetAngles()
		ang.p = 0
		ang.r = 0
		
		local vel = ang:Forward() * self.Speed
		
		if !self.Gravity then
			self.Gravity = Vector( 0 )
		end
		
		if ply:IsOnGround() then
			self.Gravity:Zero()
		else
			self.Gravity = self.Gravity + physenv.GetGravity() * FrameTime()
		end
		
		mv:SetVelocity( vel + self.Gravity )
	end,
} )

--[[-------------------------------------------------------------------------
Upgrade System
---------------------------------------------------------------------------]]
local icons = {}

if CLIENT then
	icons.gore = GetMaterial( "slc/hud/scp/pinky/gore.png", "smooth" )
	icons.charge = GetMaterial( "slc/hud/scp/pinky/charge.png", "smooth" )
	icons.armor = GetMaterial( "slc/hud/scp/pinky/armor.png", "smooth" )
	icons.rage = GetMaterial( "slc/hud/scp/pinky/rage.png", "smooth" )
	icons.tank = GetMaterial( "slc/hud/scp/pinky/tank.png", "smooth" )
	icons.berserker = GetMaterial( "slc/hud/scp/pinky/berserker.png", "smooth" )
	icons.unstoppable = GetMaterial( "slc/hud/scp/pinky/unstoppable.png", "smooth" )
	icons.bleed = GetMaterial( "slc/hud/scp/pinky/bleed.png", "smooth" )
end

DefineUpgradeSystem( "scpxxxx", {
	grid_x = 4,
	grid_y = 4,
	upgrades = {
		{ name = "gore1", cost = 1, req = {}, reqany = false, pos = { 1, 1 },
			mod = { gore_cd = 0.9, gore_dmg = 1.2 }, icon = icons.gore },
		{ name = "gore2", cost = 1, req = { "gore1" }, reqany = false, pos = { 1, 2 },
			mod = { gore_dmg = 1.4, gore_range = 1.15 }, icon = icons.gore },
		{ name = "bleed", cost = 2, req = { "gore2" }, reqany = false, pos = { 1, 3 },
			mod = { gore_cd = 0.75 }, icon = icons.bleed, active = true },
		
		{ name = "charge1", cost = 1, req = {}, reqany = false, pos = { 2, 1 },
			mod = { charge_cd = 0.85 }, icon = icons.charge },
		{ name = "charge2", cost = 1, req = { "charge1" }, reqany = false, pos = { 2, 2 },
			mod = { charge_cd = 0.7, charge_dmg = 1.25 }, icon = icons.charge },
		{ name = "charge3", cost = 2, req = { "charge2" }, reqany = false, pos = { 2, 3 },
			mod = { charge_speed = 1.2, charge_dur = 1.3 }, icon = icons.charge },
		
		{ name = "armor1", cost = 1, req = {}, reqany = false, pos = { 3, 1 },
			mod = { armor_front = 0.8 }, icon = icons.armor },
		{ name = "armor2", cost = 2, req = { "armor1" }, reqany = false, pos = { 3, 2 },
			mod = { armor_front = 0.87 }, icon = icons.armor },
		
		{ name = "rage1", cost = 1, req = {}, reqany = false, pos = { 4, 1 },
			mod = { rage_speed = 1.25 }, icon = icons.rage },
		{ name = "rage2", cost = 2, req = { "rage1" }, reqany = false, pos = { 4, 2 },
			mod = { rage_dmg = 1.25, rage_speed = 1.35 }, icon = icons.rage },
		
		{ name = "berserker", cost = 3, req = { "gore2", "rage2" }, reqany = false, pos = { 1.5, 4 },
			mod = {}, icon = icons.berserker, active = true },
		{ name = "tank", cost = 3, req = { "armor2", "rage2" }, reqany = false, pos = { 3.5, 4 },
			mod = { armor_front = 0.92 }, icon = icons.tank },
		{ name = "unstoppable", cost = 2, req = { "charge3" }, reqany = false, pos = { 2, 4 },
			mod = {}, icon = icons.unstoppable, active = true },
		
		{ name = "outside_buff", cost = 1, req = {}, reqany = false, pos = { 4, 4 }, mod = {}, active = false },
	},
	rewards = {
		{ 75, 1 },
		{ 150, 1 },
		{ 250, 1 },
		{ 350, 1 },
		{ 475, 1 },
		{ 600, 1 },
		{ 750, 1 },
		{ 900, 1 },
		{ 1100, 1 },
	}
}, SWEP )

--[[-------------------------------------------------------------------------
SCP HUD
---------------------------------------------------------------------------]]
if CLIENT then
	local hud = SCPHUDObject( "SCPXXXX", SWEP )
	hud:AddCommonSkills()
	
	hud:AddSkill( "primary" )
		:SetButton( "attack" )
		:SetMaterial( "slc/hud/scp/pinky/gore.png", "smooth" )
		:SetCooldownFunction( "GetNextPrimaryFire" )
		:SetActiveFunction( function( swep )
			return swep:GetState() == STATE_NONE
		end )
	
	hud:AddSkill( "charge" )
		:SetButton( "scp_special" )
		:SetMaterial( "slc/hud/scp/pinky/charge.png", "smooth" )
		:SetCooldownFunction( "GetNextSpecialAttack" )
		:SetActiveFunction( function( swep )
			return swep:GetState() == STATE_NONE
		end )
	
	hud:AddSkill( "armor" )
		:SetOffset( 0.5 )
		:SetMaterial( "slc/hud/scp/pinky/armor.png", "smooth" )
		:SetTextFunction( function( swep )
			local owner = swep:GetOwner()
			if !IsValid( owner ) then return "" end
			
			local reduction = swep:GetUpgradeMod( "armor_front", swep.ArmorFrontReduction )
			return math.Round( reduction * 100 ).."%"
		end )
	
	hud:AddBar( "rage_bar" )
		:SetMaterial( "slc/hud/scp/pinky/rage.png", "smooth" )
		:SetColor( Color( 200, 50, 50 ) )
		:SetProgressFunction( function( swep )
			local owner = swep:GetOwner()
			if !IsValid( owner ) then return 0 end
			
			local hp_percent = owner:Health() / owner:GetMaxHealth()
			if hp_percent > swep.RageThreshold then return 0 end
			
			return 1 - ( hp_percent / swep.RageThreshold )
		end )
		:SetVisibleFunction( function( swep )
			return swep:GetRageActive()
		end )
		:SetTextFunction( function( swep )
			local owner = swep:GetOwner()
			if !IsValid( owner ) then return "" end
			
			local hp_percent = math.Round( owner:Health() / owner:GetMaxHealth() * 100 )
			return "HP: "..hp_percent.."%"
		end )
end

--[[-------------------------------------------------------------------------
Sounds
---------------------------------------------------------------------------]]
AddSounds( "SCPXXXX.Gore", "scp/pinky/pinky_bite_0%i.ogg", 80, 1, { 95, 105 }, CHAN_WEAPON, 1, 4 )
AddSounds( "SCPXXXX.Charge", "scp/pinky/pinky_charge_roar_0%i.ogg", 90, 1, { 90, 110 }, CHAN_VOICE, 1, 2 )
AddSounds( "SCPXXXX.WallHit", "scp/pinky/pinky_wall_slam_0%i.ogg", 85, 1, 100, CHAN_BODY, 1, 2 )
AddSounds( "SCPXXXX.WallBreak", "scp/pinky/pinky_wall_slam_0%i.ogg", 95, 1, { 95, 105 }, CHAN_STATIC, 1, 2 )
AddSounds( "SCPXXXX.Step", "scp/pinky/pinky_footstep_base_0%i.ogg", 75, 0.5, { 90, 110 }, CHAN_STATIC, 1, 4 )

sound.Add( {
	name = "SCPXXXX.Rage",
	volume = 1,
	level = 90,
	pitch = { 70, 90 },
	sound = {
		"scp/pinky/pinky_anger_01.ogg",
		"scp/pinky/pinky_anger_02.ogg",
		"scp/pinky/pinky_anger_03.ogg",
		"scp/pinky/pinky_anger_04.ogg",
		"scp/pinky/pinky_anger_05.ogg",
		"scp/pinky/pinky_anger_06.ogg"
	},
	channel = CHAN_VOICE,
} )

sound.Add( {
	name = "SCPXXXX.Miss",
	volume = 1,
	level = 75,
	pitch = { 95, 105 },
	sound = {
		"scp/pinky/pinky_chomp_teeth_01.ogg",
		"scp/pinky/pinky_chomp_teeth_02.ogg",
		"scp/pinky/pinky_chomp_teeth_03.ogg",
		"scp/pinky/pinky_chomp_teeth_04.ogg"
	},
	channel = CHAN_STATIC,
} )