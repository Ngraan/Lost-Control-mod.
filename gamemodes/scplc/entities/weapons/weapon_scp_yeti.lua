-- Регистрация энтити снежка
if SERVER then
	ENT = {}
	ENT.Type = "anim"
	ENT.Base = "base_anim"
	ENT.Speed = 1500
	ENT.Gravity = Vector(0, 0, -50)
	
	function ENT:SetupDataTables()
		self:NetworkVar("Entity", 0, "YetiWeapon")
	end
	
	function ENT:Initialize()
		self.DieTime = CurTime() + 10
		self:SetModel("models/hunter/misc/sphere025x025.mdl")
		self:PhysicsInit(SOLID_NONE)
		self:SetMoveType(MOVETYPE_NONE)
		self:SetSolid(SOLID_NONE)
		self:SetMaterial("models/debug/debugwhite")
		self:SetColor(Color(255, 255, 255))
		self:SetModelScale(2, 0)
		
		local owner = self:GetOwner()
		if IsValid(owner) then
			self.Velocity = owner:GetAimVector() * self.Speed
		else
			self.Velocity = self:GetAngles():Forward() * self.Speed
		end
	end
	
	function ENT:Think()
		local ct = CurTime()
		local pos = self:GetPos()
		
		if self.DieTime <= ct then
			self:Remove()
			return
		end
		
		local owner = self:GetOwner()
		local wep = self:GetYetiWeapon()
		
		if !IsValid(owner) or !IsValid(wep) then
			self:Remove()
			return
		end
		
		local filter = {self, owner}
		local hull_size = 5
		local trace = util.TraceHull({
			start = pos,
			endpos = pos + self.Velocity * FrameTime(),
			mask = MASK_SHOT,
			filter = filter,
			mins = Vector(-hull_size, -hull_size, -hull_size),
			maxs = Vector(hull_size, hull_size, hull_size),
		})
		
		if trace.Hit then
			local ent = trace.Entity
			
			if IsValid(ent) and ent:IsPlayer() then
				if wep:CanTargetPlayer(ent) then
					local base_damage = wep.SnowballDamage or 20
					local damage = base_damage * wep:GetUpgradeMod("snowball_dmg", 1)
					ent:TakeDamage(damage, owner, owner)
					
					local slow_tier = wep:GetUpgradeMod("snowball_slow", 0)
					if slow_tier > 0 then
						ent:ApplyEffect("cold_slow", slow_tier)
					end
				end
			end
			
			-- Простой эффект взрыва снежка
			local effectdata = EffectData()
			effectdata:SetOrigin(trace.HitPos)
			effectdata:SetNormal(trace.HitNormal)
			effectdata:SetScale(1)
			util.Effect("GlassImpact", effectdata)
			
			self:EmitSound("physics/body/body_medium_impact_soft" .. math.random(1, 7) .. ".wav", 75, math.random(90, 110))
			self:Remove()
			return
		end
		
		self:SetPos(pos + self.Velocity * FrameTime())
		self.Velocity = self.Velocity + self.Gravity * FrameTime()
		self:NextThink(ct)
		return true
	end
	
	scripted_ents.Register(ENT, "slc_yeti_snowball")
end

if CLIENT then
	ENT = {}
	ENT.Type = "anim"
	ENT.Base = "base_anim"
	
	function ENT:Draw()
		self:DrawModel()
		local pos = self:GetPos()
		
		-- Маленькие круглые снежинки
		local emitter = ParticleEmitter(pos, false)
		if emitter then
			for i = 1, 2 do
				local particle = emitter:Add("effects/spark", pos + VectorRand() * 3)
				if particle then
					particle:SetDieTime(0.3)
					particle:SetStartAlpha(255)
					particle:SetEndAlpha(0)
					particle:SetStartSize(2)
					particle:SetEndSize(0.5)
					particle:SetRoll(math.Rand(0, 360))
					particle:SetColor(255, 255, 255)
					particle:SetAirResistance(100)
					particle:SetGravity(Vector(0, 0, -50))
					particle:SetVelocity(VectorRand() * 20)
				end
			end
			emitter:Finish()
		end
		
		-- Свечение
		local size = 20
		render.SetMaterial(Material("sprites/light_glow02_add"))
		render.DrawSprite(pos, size, size, Color(255, 255, 255, 150))
	end
	
	function ENT:DrawTranslucent()
		self:Draw()
	end
	
	scripted_ents.Register(ENT, "slc_yeti_snowball")
end

SWEP.Base = "weapon_scp_base"
SWEP.PrintName = "SCP-YETI"

SWEP.HoldType = "normal"
SWEP.UseCustomDT = true

SWEP.DisableDamageEvent = true

SWEP.PassiveRadius = 2000 ^ 2
SWEP.SoundRadius = 800

SWEP.InfectionTime = 12
SWEP.SnowballCooldown = 3
SWEP.SnowballDamage = 20
SWEP.SnowballSpeed = 25

SWEP.MeleeCooldown = 2
SWEP.MeleeDamage = 30

function SWEP:SetupDataTables()
	self:CallBaseClass("SetupDataTables")

	self:NetworkVar("Int", "Infections")
	self:NetworkVar("Int", "Nearby")
	self:NetworkVar("Float", "Infection")
	self:NetworkVar("Float", "Snowball")
end

function SWEP:Initialize()
	self:SetHoldType(self.HoldType)
	self:InitializeLanguage("SCPYETI")
	self:InitializeHUD()

	self:SetSnowball(-1)
	self.Infected = {}
	self.SoundPlayers = {}

	self.Data["alive_yeti"] = 0
end

SWEP.NextProtectionTick = 0
function SWEP:Think()
	self:SoundThink()
	if CLIENT or ROUND.preparing then return end

	if ROUND.post then
		return
	end
	
	local owner = self:GetOwner()
	local ct = CurTime()

	if self.NextProtectionTick <= ct then
		self.NextProtectionTick = self.NextProtectionTick + 0.5

		if self.NextProtectionTick < ct then
			self.NextProtectionTick = ct + 0.5
		end

		local nearby = 0
		local pos = owner:GetPos()

		self.Data["alive_yeti"] = 0

		for i, v in ipairs(player.GetAll()) do
			if v:SCPClass() != CLASSES.SCPYETI then continue end
	
			local wep = v:GetSCPWeapon()
			if !IsValid(wep) then continue end

			self.Data["alive_yeti"] = (self.Data["alive_yeti"] or 0) + 1

			if v:GetPos():DistToSqr(pos) <= self.PassiveRadius then
				nearby = nearby + 1
			end
		end

		self:SetNearby(nearby)
	end

	local infection = self:GetInfection()
	if infection > 0 then
		if infection < ct then
			self:FinishInfection()
		elseif !IsValid(self.InfectionTarget) then
			self:StopInfection()
		end
	end
end

SWEP.NextSoundTick = 0
function SWEP:SoundThink()
	if CLIENT then return end

	local ct = CurTime()

	if self.NextSoundTick > ct then return end
	self.NextSoundTick = ct + 1

	local owner = self:GetOwner()
	local pos = owner:GetPos()
	local radius = self.SoundRadius ^ 2

	for i, v in ipairs(player.GetAll()) do
		local status = self:CanTargetPlayer(v) and v:GetPos():DistToSqr(pos) <= radius

		if status and !self.SoundPlayers[v] then
			v:PlayAmbient("sfx/skidding.wav", true, false, function(ply)
				return !IsValid(self) or !self.SoundPlayers[ply]
			end)
		end

		self.SoundPlayers[v] = status
	end
end

local attack_trace = {}
attack_trace.mins = Vector(-4, -4, -4)
attack_trace.maxs = Vector(4, 4, 4)
attack_trace.mask = MASK_SHOT
attack_trace.output = attack_trace

function SWEP:PrimaryAttack()
	if CLIENT or ROUND.preparing or ROUND.post then return end

	local ct = CurTime()
	if self:GetInfection() > ct then return end

	local owner = self:GetOwner()
	if !owner:IsOnGround() then return end

	local pos = owner:GetShootPos()

	attack_trace.start = pos
	attack_trace.endpos = pos + owner:GetAimVector() * 75
	attack_trace.filter = owner

	owner:LagCompensation(true)
	local tr = util.TraceLine(attack_trace)
	owner:LagCompensation(false)

	local ent = tr.Entity
	if !IsValid(ent) then return end
	
	-- Анимация удара (как у зомби)
	owner:DoAnimationEvent(ACT_GMOD_GESTURE_RANGE_ZOMBIE, 0)
	
	if !ent:IsPlayer() then
		self:SCPDamageEvent(ent, 50)
		self:SetNextPrimaryFire(ct + self.MeleeCooldown)
		return
	end

	if !self:CanTargetPlayer(ent) then return end

	local dmg = self.MeleeDamage * self:GetUpgradeMod("melee_dmg", 1)
	
	ent:TakeDamage(dmg, owner, owner)
	
	if self:HasUpgrade("fracture_chance") and SLCRandom(100) <= self:GetUpgradeMod("fracture_chance") then
		ent:ApplyEffect("fracture")
	end
	
	if self:HasUpgrade("choke_chance") and SLCRandom(100) <= self:GetUpgradeMod("choke_chance") then
		ent:ApplyEffect("gas_choke")
	end

	self:SetNextPrimaryFire(ct + self.MeleeCooldown * self:GetUpgradeMod("melee_cd", 1))
	owner:EmitSound("SCPYETI.Attack")
end

function SWEP:SecondaryAttack()
	if CLIENT or ROUND.preparing or ROUND.post then return end

	local ct = CurTime()
	if self:GetInfection() > ct then return end

	local owner = self:GetOwner()

	self:SetNextSecondaryFire(ct + self.SnowballCooldown * self:GetUpgradeMod("snowball_cd", 1))

	-- Анимация броска (как у зомби)
	owner:DoAnimationEvent(ACT_GMOD_GESTURE_RANGE_ZOMBIE_SPECIAL, 0)
	
	local snowball = ents.Create("slc_yeti_snowball")
	if !IsValid(snowball) then return end

	local shoot_pos = owner:GetShootPos()
	local shoot_ang = owner:EyeAngles()
	
	-- Немного смещаем позицию для лучшей видимости
	local forward = shoot_ang:Forward()
	local right = shoot_ang:Right()
	
	snowball:SetPos(shoot_pos + forward * 20 + right * 5)
	snowball:SetAngles(shoot_ang)
	snowball:SetOwner(owner)
	snowball:SetYetiWeapon(self)
	snowball:Spawn()

	owner:EmitSound("SCPYETI.Snowball")
end

function SWEP:Reload()
	if SERVER or ROUND.preparing or ROUND.post then return end
	if self:GetInfection() >= CurTime() then return end

	local owner = self:GetOwner()
	if owner:IsHolding(self, "yeti_infection") then return end

	local pos = owner:GetShootPos()
	local ent = util.TraceLine({
		start = pos,
		endpos = pos + owner:GetAimVector() * 75,
		filter = owner,
		mask = MASK_SHOT
	}).Entity

	if !IsValid(ent) or ent:GetClass() != "prop_ragdoll" or ent:GetNWInt("team", TEAM_SCP) == TEAM_SCP or ent:GetNWBool("invalid_ragdoll", false) then return end

	owner:StartHold(self, "yeti_infection", IN_RELOAD, 0, function()
		CloseWheelMenu()
	end, true)

	local options = {
		{
			mat = nil,
			name = self.Lang.infection_name or "Infect",
			desc = self.Lang.infection_desc or "Raise this corpse as infected yeti",
			disabled = false,
			data = 1
		}
	}

	OpenWheelMenu(options, function(selected)
		if !selected then return end
		net.Ping("YETIInfection", selected)
	end, function()
		return !IsValid(self) or owner:UpdateHold(self, "yeti_infection") != nil
	end)
end

function SWEP:StartInfection()
	if ROUND.preparing or ROUND.post then return end

	local ct = CurTime()
	if self:GetInfection() >= ct then return end

	local owner = self:GetOwner()

	local pos = owner:GetShootPos()
	local ent = util.TraceLine({
		start = pos,
		endpos = pos + owner:GetAimVector() * 85,
		filter = owner,
		mask = MASK_SHOT
	}).Entity

	if !IsValid(ent) or ent:GetClass() != "prop_ragdoll" or !ent.Data or ent.Data.team == TEAM_SCP or ent.Data.invalid then return end

	self.InfectionTarget = ent
	self:SetInfection(ct + self.InfectionTime - self:GetUpgradeMod("infection_time", 0))
end

function SWEP:StopInfection()
	self.InfectionTarget = nil
	self:SetInfection(0)
	self:HUDNotify("infection_failed")
end

function SWEP:FinishInfection()
	if ROUND.preparing or ROUND.post then return end

	local ent = self.InfectionTarget
	if !IsValid(ent) then
		self:StopInfection()
		return
	end

	if !ent.Data or ent.Data.team == TEAM_SCP or ent.Data.invalid then
		self:StopInfection()
		return
	end

	local ply = ent:GetOwner()
	local low = false

	if !IsValid(ply) or !ply:IsValidSpectator(true, true) or ply:GetInfoNum("cvar_slc_zombie_optout", 0) == 1 then
		local unused = {}
		local unused_low = {}

		repeat
			ply, low = QueueRemove(true)
			if IsValid(ply) then
				if ply:GetInfoNum("cvar_slc_zombie_optout", 0) == 0 then
					break
				end

				table.insert(low and unused_low or unused, ply)
			end
		until ply == NULL

		for i, v in ipairs(unused) do
			QueueInsert(v, true)
		end

		for i, v in ipairs(unused_low) do
			QueueInsertSuicide(v, true)
		end
	end

	if !IsValid(ply) then
		self:StopInfection()
		return
	end

	local owner = self:GetOwner()
	local surg = self:GetInfections()

	-- Сохраняем позицию трупа до удаления
	local corpse_pos = ent:GetPos() + Vector(0, 0, 8)
	local corpse_ang = owner:EyeAngles()
	
	-- Спавним игрока
	GetSCP("SCPYETI"):SetupPlayer(ply, true, nil, owner)
	
	-- Удаляем труп
	ent:Remove()
	
	-- Телепортируем к месту трупа
	timer.Simple(0.1, function()
		if IsValid(ply) then
			ply:SetPos(corpse_pos)
			ply:SetEyeAngles(corpse_ang)
		end
	end)
	self.InfectionTarget = nil
	self:SetInfection(0)
	self:SetInfections(surg + 1)
	self:AddScore(1)
	owner:AddFrags(2)
	AddRoundStat("yeti")
end

--[[-------------------------------------------------------------------------
SCP Hooks
---------------------------------------------------------------------------]]
SCPHook("SCPYETI", "StartCommand", function(ply, cmd)
	if ply:SCPClass() != CLASSES.SCPYETI then return end

	local wep = ply:GetSCPWeapon()
	if !IsValid(wep) or wep:GetInfection() <= CurTime() then return end

	cmd:ClearMovement()
	cmd:ClearButtons()
	cmd:SetButtons(IN_DUCK)
end)

if SERVER then
	net.ReceivePing("YETIInfection", function(data, ply)
		if ply:SCPClass() != CLASSES.SCPYETI then return end

		local wep = ply:GetSCPWeapon()
		if !IsValid(wep) then return end

		wep:StartInfection()
	end)
end

local icons = {}

if CLIENT then
	icons.melee = GetMaterial("slc/hud/upgrades/scp/yeti/melee.png", "smooth")
	icons.snowball = GetMaterial("slc/hud/upgrades/scp/yeti/snowball.png", "smooth")
	icons.infection = GetMaterial("slc/hud/upgrades/scp/yeti/infection.png", "smooth")
end

DefineUpgradeSystem("scpyeti", {
	grid_x = 4,
	grid_y = 4,
	upgrades = {
		{ name = "melee1", cost = 1, req = {}, reqany = false, pos = { 1, 1 },
			mod = { melee_dmg = 1.2, melee_cd = 0.9 }, icon = icons.melee, active = false },
		{ name = "melee2", cost = 1, req = { "melee1" }, reqany = false, pos = { 1, 2 },
			mod = { melee_dmg = 1.4 }, icon = icons.melee, active = false },
		{ name = "fracture_chance", cost = 2, req = { "melee2" }, reqany = false, pos = { 0.5, 3 },
			mod = { fracture_chance = 25 }, icon = icons.melee, active = false },
		{ name = "choke_chance", cost = 2, req = { "melee2" }, reqany = false, pos = { 1.5, 3 },
			mod = { choke_chance = 25 }, icon = icons.melee, active = false },

		{ name = "snowball1", cost = 1, req = {}, reqany = false, pos = { 3, 1 },
			mod = { snowball_dmg = 1.25, snowball_slow = 1 }, icon = icons.snowball, active = false },
		{ name = "snowball2", cost = 1, req = { "snowball1" }, reqany = false, pos = { 3, 2 },
			mod = { snowball_dmg = 1.5, snowball_slow = 2 }, icon = icons.snowball, active = false },
		{ name = "snowball3", cost = 2, req = { "snowball2" }, reqany = false, pos = { 3, 3 },
			mod = { snowball_dmg = 1.75, snowball_slow = 3 }, icon = icons.snowball, active = false },

		{ name = "infection1", cost = 1, req = {}, reqany = false, pos = { 2, 1 },
			mod = { infection_time = 3 }, additive = true, icon = icons.infection, active = false },

		{ name = "outside_buff", cost = 1, req = {}, reqany = false, pos = { 4, 4 }, mod = {}, active = false },
	},
	rewards = {
		{ 1, 1 },
		{ 2, 1 },
		{ 3, 1 },
		{ 4, 1 },
		{ 5, 1 },
		{ 7, 1 },
		{ 9, 1 },
	}
}, SWEP)

if CLIENT then
	local hud = SCPHUDObject("SCPYETI", SWEP)
	hud:AddCommonSkills()

	hud:AddSkill("melee")
		:SetButton("attack")
		:SetMaterial("slc/hud/scp/yeti/melee.png", "smooth")
		:SetCooldownFunction("GetNextPrimaryFire")

	hud:AddSkill("infection")
		:SetButton("reload")
		:SetMaterial("slc/hud/scp/yeti/infection.png", "smooth")
		:SetTextFunction("GetInfections")

	hud:AddSkill("snowball")
		:SetButton("attack2")
		:SetMaterial("slc/hud/scp/yeti/snowball.png", "smooth")
		:SetCooldownFunction("GetNextSecondaryFire")

	hud:AddSkill("passive")
		:SetOffset(0.5)
		:SetMaterial("slc/hud/scp/yeti/passive.png", "smooth")
		:SetTextFunction("GetNearby")

	hud:AddBar("infection_bar")
		:SetMaterial("slc/hud/scp/yeti/infection.png", "smooth")
		:SetColor(Color(145, 236, 200))
		:SetTextFunction(function(swep, hud_obj, this)
			local time = swep:GetInfection() - CurTime()
			if time >= 0 then
				this.last_progress = time
				return math.Round(time).."s"
			elseif this.last_progress then
				return math.Round(this.last_progress).."s"
			end
		end)
		:SetProgressFunction(function(swep)
			return (swep:GetInfection() - CurTime()) / (swep.InfectionTime - swep:GetUpgradeMod("infection_time", 0))
		end)
		:SetVisibleFunction(function(swep)
			return swep:GetInfection() >= CurTime()
		end)
end

AddSounds("SCPYETI.Attack", "npc/zombie/claw_strike2.wav", 80, 1, 100, CHAN_STATIC, 0, 3)
sound.Add{
	name = "SCPYETI.Snowball",
	sound = "physics/body/body_medium_impact_soft1.wav",
	volume = 0.8,
	level = 70,
	pitch = 120,
	channel = CHAN_WEAPON,
}