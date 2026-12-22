SWEP.Base = "item_slc_holster"
SWEP.Language = "SCI_ABILITY"

SWEP.AbilityDuration = 10
SWEP.WallhackDuration = 5
SWEP.ActivationTime = 0.3
SWEP.Cooldown = 120
SWEP.Radius = 800

SWEP.WallhackActivationTime = 6  
SWEP.WallhackCooldown = 300      

SWEP.ABILITY_SPEED = 1
SWEP.ABILITY_SLOW = 2
SWEP.ABILITY_WALLHACK = 3

SWEP.SpyClasses = {
	"ciagent",
	"gocagent",
	"shagent",
	"cispy",
	"lightcispy",
	"heavycispy",
}

function SWEP:SetupDataTables()
	self:CallBaseClass("SetupDataTables")
	
	self:AddNetworkVar("NextUse", "Float")
	self:AddNetworkVar("AbilityType", "Int")
	self:AddNetworkVar("UsesCount", "Int")
	self:AddNetworkVar("IsActivating", "Bool")
end

function SWEP:Initialize()
	self:CallBaseClass("Initialize")
	self:SetNextUse(0)
	self:SetUsesCount(0)
	self:SetIsActivating(false)
	
	self.SpyTargets = {}
	self.SpyHaloTable = {}
	self.WallhackEndTime = 0
	
	if SERVER then
		local ability = math.random(1, 3)
		self:SetAbilityType(ability)
	end
end

function SWEP:Deploy()
	self:CallBaseClass("Deploy")
	
	if CLIENT then
		timer.Simple(0.1, function()
			if IsValid(self) then
				self:PrintStatus()
			end
		end)
	end
	
	return true
end

function SWEP:IsPlayerSpy(ply)
	if !IsValid(ply) then return false end
	
	local class = ply:SCPClass()
	for _, spy_class in ipairs(self.SpyClasses) do
		if class == spy_class then
			return true
		end
	end
	
	return false
end

if SERVER then
	util.AddNetworkString("SLCSciAbilityUsed")
	util.AddNetworkString("SLCSciWallhackTargets")
	
	function SWEP:PrimaryAttack()
		if ROUND.preparing or ROUND.post then return end
		if self:GetIsActivating() then return end
		
		local owner = self:GetOwner()
		if !IsValid(owner) then return end
		
		if CurTime() < self:GetNextUse() then
			PlayerMessage("ability_wait", owner)
			return
		end
		
		local ability = self:GetAbilityType()
		
		local activation_time = ability == self.ABILITY_WALLHACK and self.WallhackActivationTime or self.ActivationTime
		
		self:SetIsActivating(true)
		owner:EmitSound("items/medshot4.wav", 70, 100)
		
		owner:StartSLCTask("sci_ability", activation_time, function(ply)
			return IsValid(self) and owner:KeyDown(IN_ATTACK)
		end, {
			name = "lang:WEAPONS.SCI_ABILITY.activating",
			c2 = Color(125, 200, 255)
		}, bit.bor(IN_ATTACK, CAMERA_MASK)):Then(function()
			if !IsValid(owner) or !IsValid(self) then return end
			
			self:SetIsActivating(false)
			
			if ability == self.ABILITY_SPEED then
				self:UseSpeedBoost(owner)
				owner:ApplyEffect("sci_ability_speed_cooldown")
			elseif ability == self.ABILITY_SLOW then
				self:UseSlowSCPs(owner)
				owner:ApplyEffect("sci_ability_slow_cooldown")
			elseif ability == self.ABILITY_WALLHACK then
				self:UseSpyWallhack(owner)
				owner:ApplyEffect("sci_ability_wallhack_cooldown")
			end
			
			local cooldown = ability == self.ABILITY_WALLHACK and self.WallhackCooldown or self.Cooldown
			self:SetNextUse(CurTime() + cooldown)
			self:SetUsesCount(self:GetUsesCount() + 1)
		end):Catch(function()
			if IsValid(self) then
				self:SetIsActivating(false)
			end
		end)
	end
	
	function SWEP:UseSpeedBoost(owner)
		local affected = 0
		
		for _, ply in ipairs(player.GetAll()) do
			if ply:Alive() and ply:GetPos():Distance(owner:GetPos()) <= self.Radius then
				if ply:SCPTeam() != TEAM_SCP then
					affected = affected + 1
					ply:ApplyEffect("sci_speed_boost", owner)
					
					local effectdata = EffectData()
					effectdata:SetOrigin(ply:GetPos())
					effectdata:SetMagnitude(2)
					effectdata:SetScale(1)
					util.Effect("TeslaHitBoxes", effectdata)
					
					ply:EmitSound("items/battery_pickup.wav", 70, 150)
					PlayerMessage("speed_boost_active", ply)
				end
			end
		end
		
		owner:EmitSound("items/suitchargeok1.wav", 75, 100)
		
		net.Start("SLCSciAbilityUsed")
		net.WriteInt(self.ABILITY_SPEED, 8)
		net.WriteInt(affected, 8)
		net.Send(owner)
	end
	
	function SWEP:UseSlowSCPs(owner)
		local affected = 0
		
		for _, ply in ipairs(player.GetAll()) do
			if ply:Alive() and ply:SCPTeam() == TEAM_SCP and ply:GetPos():Distance(owner:GetPos()) <= self.Radius then
				affected = affected + 1
				ply:ApplyEffect("sci_slow_scp", owner)
				
				local effectdata = EffectData()
				effectdata:SetOrigin(ply:GetPos())
				effectdata:SetMagnitude(1)
				effectdata:SetScale(2)
				util.Effect("StunstickImpact", effectdata)
				
				ply:EmitSound("ambient/levels/labs/electric_explosion1.wav", 70, 80)
				PlayerMessage("slow_effect_active", ply)
			end
		end
		
		owner:EmitSound("weapons/physcannon/energy_sing_explosion2.wav", 75, 120)
		
		net.Start("SLCSciAbilityUsed")
		net.WriteInt(self.ABILITY_SLOW, 8)
		net.WriteInt(affected, 8)
		net.Send(owner)
	end
	
	function SWEP:UseSpyWallhack(owner)
		local spies = {}
		
		for _, ply in ipairs(player.GetAll()) do
			if ply:Alive() and ply ~= owner and ply:GetPos():Distance(owner:GetPos()) <= self.Radius then
				if self:IsPlayerSpy(ply) then
					table.insert(spies, ply)
					
					ply.SciWallhackActive = true
					ply.SciWallhackOwner = owner
					ply.SciWallhackEnd = CurTime() + self.WallhackDuration
					
					ply:EmitSound("buttons/button10.wav", 60, 80)
					PlayerMessage("spy_detected", ply)
				end
			end
		end
		
		if #spies > 0 then
			owner:EmitSound("items/nvg_on.wav", 75, 100)
			
			self.WallhackEndTime = CurTime() + self.WallhackDuration
			self.NextSpyNetwork = 0
			
			timer.Create("SciWallhack_" .. owner:SteamID64(), self.WallhackDuration, 1, function()
				if IsValid(owner) and IsValid(self) then
					for _, spy in ipairs(spies) do
						if IsValid(spy) then
							spy.SciWallhackActive = false
							spy.SciWallhackOwner = nil
							spy.SciWallhackEnd = nil
						end
					end
					
					self.WallhackEndTime = 0
					PlayerMessage("wallhack_end", owner)
				end
			end)
			
			net.Start("SLCSciAbilityUsed")
			net.WriteInt(self.ABILITY_WALLHACK, 8)
			net.WriteInt(#spies, 8)
			net.Send(owner)
		else
			PlayerMessage("no_spies_found", owner)
		end
	end
	
	SWEP.NextSpyNetwork = 0
	function SWEP:Think()
		if CLIENT or ROUND.preparing or ROUND.post then return end
		
		local owner = self:GetOwner()
		if !IsValid(owner) then return end
		
		local ct = CurTime()
		
		if self.WallhackEndTime > ct and self.NextSpyNetwork < ct then
			self.NextSpyNetwork = ct + 0.5
			
			local spies = {}
			for _, ply in ipairs(player.GetAll()) do
				if IsValid(ply) and ply.SciWallhackActive and ply.SciWallhackOwner == owner then
					table.insert(spies, ply)
				end
			end
			
			if #spies > 0 then
				net.Start("SLCSciWallhackTargets")
				net.WriteUInt(#spies, 8)
				
				for _, spy in ipairs(spies) do
					net.WriteEntity(spy)
					net.WriteVector(spy:GetPos() + spy:OBBCenter())
				end
				
				net.Send(owner)
			end
		end
	end
end

EFFECTS.RegisterEffect("sci_speed_boost", {
	duration = 10,
	stacks = 0,
	tiers = {
		{ icon = Material("slc/hud/effects/decay.png") },
	},
	cantarget = scp_spec_filter,
	begin = function(self, ply, tier, args, refresh)
		if SERVER then
			self.OriginalWalk = ply:GetWalkSpeed()
			self.OriginalRun = ply:GetRunSpeed()
			
			ply:SetWalkSpeed(self.OriginalWalk * 1.3)
			ply:SetRunSpeed(self.OriginalRun * 1.3)
		end
	end,
	finish = function(self, ply, tier, args, interrupt)
		if SERVER then
			if self.OriginalWalk then
				ply:SetWalkSpeed(self.OriginalWalk)
			end
			if self.OriginalRun then
				ply:SetRunSpeed(self.OriginalRun)
			end
			
			PlayerMessage("speed_boost_end", ply)
		end
	end,
	hide = true,
})

EFFECTS.RegisterEffect("sci_slow_scp", {
	duration = 10,
	stacks = 0,
	tiers = {
		{ icon = Material("slc/hud/effects/decay.png") },
	},
	cantarget = function(ply)
		return ply:SCPTeam() == TEAM_SCP
	end,
	begin = function(self, ply, tier, args, refresh)
		if SERVER then
			self.OriginalWalk = ply:GetWalkSpeed()
			self.OriginalRun = ply:GetRunSpeed()
			
			ply:SetWalkSpeed(self.OriginalWalk * 0.6)
			ply:SetRunSpeed(self.OriginalRun * 0.6)
		end
	end,
	finish = function(self, ply, tier, args, interrupt)
		if SERVER then
			if self.OriginalWalk then
				ply:SetWalkSpeed(self.OriginalWalk)
			end
			if self.OriginalRun then
				ply:SetRunSpeed(self.OriginalRun)
			end
			
			PlayerMessage("slow_effect_end", ply)
		end
	end,
	hide = true,
})

if CLIENT then
	SWEP.LastCD = 0
	SWEP.SpyTargets = {}
	SWEP.SpyHaloTable = {}
	SWEP.WallhackDieTime = 0
	
	local color_ready = Color(125, 225, 255)
	local color_wait = Color(225, 125, 125)
	local color_success = Color(125, 255, 125)
	local color_red = Color(255, 0, 0)
	
	net.Receive("SLCSciAbilityUsed", function()
		local ability = net.ReadInt(8)
		local affected = net.ReadInt(8)
		
		local lang_table = LANG.WEAPONS and LANG.WEAPONS.SCI_ABILITY or {}
		local ability_names = {
			[1] = lang_table.speed_boost or "Speed Boost",
			[2] = lang_table.slow_scps or "Slow SCPs",
			[3] = lang_table.spy_wallhack or "Spy Wallhack"
		}
		
		local msg = lang_table.used_message or "%s used! Affected: %d"
		chat.AddText(color_success, string.format(msg, ability_names[ability], affected))
	end)
	
	net.Receive("SLCSciWallhackTargets", function()
		local ply = LocalPlayer()
		local wep = ply:GetActiveWeapon()
		if !IsValid(wep) or wep:GetClass() != "item_slc_sci_abilities" then return end
		
		wep.SpyTargets = {}
		wep.WallhackDieTime = CurTime() + 1.5
		
		local count = net.ReadUInt(8)
		for i = 1, count do
			wep.SpyTargets[i] = {
				ply = net.ReadEntity(),
				pos = net.ReadVector()
			}
		end
	end)
	
	function SWEP:Think()
		local time = self:GetNextUse() - CurTime()
		if self.LastCD > 0 and time <= 0 then
			self:PrintStatus()
		end
		self.LastCD = time
	end
	
	function SWEP:PrintStatus()
		if !IsFirstTimePredicted() then return end
		
		local time = self:GetNextUse() - CurTime()
		local ability = self:GetAbilityType()
		
		local ability_names = {
			[1] = self.Lang.speed_boost or "Speed Boost",
			[2] = self.Lang.slow_scps or "Slow SCPs",
			[3] = self.Lang.spy_wallhack or "Spy Wallhack"
		}
		
		local txt, color
		
		if time <= 0 then
			color = color_ready
			txt = self.Lang.ready or "Ready"
		else
			color = color_wait
			txt = (self.Lang.wait or "Wait") .. " " .. math.ceil(time) .. "s"
		end
		
		chat.AddText(
			self.Lang.ability or "Ability", ": ",
			Color(255, 200, 100), ability_names[ability] or "Unknown",
			" | ", color, txt
		)
	end
	
	hook.Add("HUDPaint", "SciAbilitySpyRings", function()
		local ply = LocalPlayer()
		if !IsValid(ply) then return end
		
		local wep = ply:GetActiveWeapon()
		if !IsValid(wep) or wep:GetClass() != "item_slc_sci_abilities" then return end
		if wep.WallhackDieTime <= CurTime() then return end
		
		surface.SetDrawColor(255, 0, 0)
		draw.NoTexture()
		
		for i, v in ipairs(wep.SpyTargets) do
			if !IsValid(v.ply) then continue end
			
			if v.ply:IsDormant() then
				local scr = v.pos:ToScreen()
				if !scr.visible then continue end
				
				surface.DrawRing(scr.x, scr.y, 4, 2, 360, 12, 1)
			else
				table.insert(wep.SpyHaloTable, v.ply)
			end
		end
	end)
	
	hook.Add("PreDrawHalos", "SciAbilitySpyHalo", function()
		local ply = LocalPlayer()
		if !IsValid(ply) then return end
		
		local wep = ply:GetActiveWeapon()
		if !IsValid(wep) or wep:GetClass() != "item_slc_sci_abilities" then return end
		if #wep.SpyHaloTable == 0 then return end
		
		halo.Add(wep.SpyHaloTable, color_red, 3, 3, 1, true, true)
		wep.SpyHaloTable = {}
	end)
end