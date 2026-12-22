SWEP.Base = "item_slc_holster"
SWEP.Language = "CORPSE_EATER"

SWEP.EatDuration = 5
SWEP.HealAmount = 25
SWEP.MaxHealth = 350
SWEP.Cooldown = 30

function SWEP:SetupDataTables()
	self:CallBaseClass("SetupDataTables")
	
	self:AddNetworkVar("NextEat", "Float")
	self:AddNetworkVar("CorpsesEaten", "Int")
	self:AddNetworkVar("IsEating", "Bool")
end

function SWEP:Initialize()
	self:CallBaseClass("Initialize")
	self:SetNextEat(0)
	self:SetCorpsesEaten(0)
	self:SetIsEating(false)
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

function SWEP:PrimaryAttack()
	if ROUND.preparing or ROUND.post then return end
	if self:GetIsEating() then return end
	
	local owner = self:GetOwner()
	if !IsValid(owner) then return end
	
	if CurTime() < self:GetNextEat() then
		if CLIENT then
			PlayerMessage("corpse_wait", owner)
		end
		return
	end
	
	if CLIENT then return end
	
	local start = owner:GetShootPos()
	local tr = util.TraceLine({
		start = start,
		endpos = start + owner:GetAimVector() * 80,
		filter = owner,
		mask = MASK_SOLID,
	})
	
	if !tr.Hit then return end
	
	local ent = tr.Entity
	
	if !IsValid(ent) or ent:GetClass() != "prop_ragdoll" then 
		PlayerMessage("corpse_invalid", owner)
		return 
	end
	
	if ent.Data and ent.Data.team == TEAM_SCP then
		PlayerMessage("corpse_invalid_scp", owner)
		return
	end
	
	if ent.CorpseEaten then
		PlayerMessage("corpse_invalid", owner)
		return
	end
	
	self:SetIsEating(true)
	owner:EmitSound("npc/barnacle/barnacle_tongue_pull"..math.random(1,3)..".wav", 75, 100)
	
	owner:StartSLCTask("corpse_eater", self.EatDuration, function(ply)
		return IsValid(self) and IsValid(ent) and owner:KeyDown(IN_ATTACK)
	end, {
		name = "lang:WEAPONS.CORPSE_EATER.progress",
		c2 = Color(215, 45, 45)
	}, bit.bor(IN_ATTACK, CAMERA_MASK)):Then(function()
		if !IsValid(ent) or !IsValid(owner) or !IsValid(self) then return end
		
		self:SetIsEating(false)
		
		ent.CorpseEaten = true
		
		local current_hp = owner:Health()
		local new_hp = math.min(current_hp + self.HealAmount, self.MaxHealth)
		
		if owner:GetMaxHealth() < self.MaxHealth then
			owner:SetMaxHealth(math.min(owner:GetMaxHealth() + self.HealAmount, self.MaxHealth))
		end
		
		owner:SetHealth(new_hp)
		
		self:SetCorpsesEaten(self:GetCorpsesEaten() + 1)
		self:SetNextEat(CurTime() + self.Cooldown)
		
		owner:ApplyEffect("corpse_eater_cooldown")
		
		owner:EmitSound("npc/barnacle/barnacle_gulp"..math.random(1,2)..".wav", 75, 100)
		timer.Simple(0.5, function()
			if IsValid(owner) then
				owner:EmitSound("npc/barnacle/barnacle_digesting"..math.random(1,2)..".wav", 75, 100)
			end
		end)
		
		local effectdata = EffectData()
		effectdata:SetOrigin(ent:GetPos())
		effectdata:SetScale(2)
		util.Effect("bloodspray", effectdata)
		
		ent:SetColor(Color(255, 255, 255, 50))
		ent:SetRenderMode(RENDERMODE_TRANSALPHA)
		
		timer.Simple(2, function()
			if IsValid(ent) then
				ent:Remove()
			end
		end)
		
		net.Start("SLCCorpseEatenMessage")
		net.WriteInt(new_hp, 16)
		net.WriteInt(owner:GetMaxHealth(), 16)
		net.WriteInt(self:GetCorpsesEaten(), 16)
		net.Send(owner)
	end):Catch(function()
		if IsValid(self) then
			self:SetIsEating(false)
		end
	end)
end

if SERVER then
	util.AddNetworkString("SLCCorpseEatenMessage")
end

if CLIENT then
	SWEP.LastCD = 0
	
	local color_ready = Color(125, 225, 125)
	local color_wait = Color(225, 125, 125)
	local color_success = Color(125, 225, 125)
	
	net.Receive("SLCCorpseEatenMessage", function()
		local hp = net.ReadInt(16)
		local maxhp = net.ReadInt(16)
		local corpses = net.ReadInt(16)
		
		local lang_table = LANG.WEAPONS and LANG.WEAPONS.CORPSE_EATER or {}
		local msg = lang_table.eaten_message or "HP: %d/%d | Corpses: %d"
		
		chat.AddText(color_success, string.format(msg, hp, maxhp, corpses))
	end)
	
	function SWEP:Think()
		local time = self:GetNextEat() - CurTime()
		if self.LastCD > 0 and time <= 0 then
			self:PrintStatus()
		end
		self.LastCD = time
	end
	
	function SWEP:PrintStatus()
		if !IsFirstTimePredicted() then return end
		
		local time = self:GetNextEat() - CurTime()
		
		local txt, color
		
		if time <= 0 then
			color = color_ready
			txt = self.Lang.ready or "Ready"
		else
			color = color_wait
			txt = (self.Lang.wait or "Wait") .. " " .. math.ceil(time) .. "s"
		end
		
		chat.AddText((self.Lang.skill or "Corpse Eater") .. ": ", color, txt)
	end
end