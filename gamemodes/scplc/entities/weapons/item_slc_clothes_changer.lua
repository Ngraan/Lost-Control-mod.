SWEP.Base = "item_slc_holster"
SWEP.Language = "CLOTHES_CHANGER"

SWEP.Cooldown = 240
SWEP.IDDuration = 180

function SWEP:SetupDataTables()
	self:CallBaseClass("SetupDataTables")

	self:AddNetworkVar("Float", "IDTime")
end

function SWEP:Deploy()
	self:CallBaseClass("Deploy")
	
	if CLIENT then
		timer.Simple(0.1, function()
			if IsValid(self) then
				self:PrintCooldown()
			end
		end)
	end
	
	return true
end

function SWEP:PrimaryAttack()
	if ROUND.preparing or ROUND.post then return end

	local owner = self:GetOwner()
	if owner:GetVest() > 0 then
		if CLIENT then
			chat.AddText(self.Lang.vest)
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
	if !IsValid(ent) or ent:GetClass() != "prop_ragdoll" or !ent.Data or !ent.Data.team or ent.Data.team == TEAM_SCP then return end

	owner:StartSLCTask("clothes_changer", 10, function(ply)
		return IsValid(self) and owner:KeyDown(IN_ATTACK)
	end, {
		name = "lang:WEAPONS.CLOTHES_CHANGER.progress",
		c2 = Color(215, 255, 45)
	}, bit.bor(IN_ATTACK, CAMERA_MASK)):Then(function()
		if !IsValid(ent) or !IsValid(self) then return end

		self:SetNextPrimaryFire(CurTime() + self.Cooldown)
		owner:FullSwapModels(ent)
		
		owner:ApplyEffect("clothes_changer_cooldown")

		if !ent.Data or !ent.Data.team or !ent.Data.class or ent.Data.id_stolen then
			PlayerMessage("tailor_fail", owner)
			return
		end

		ent.Data.id_stolen = true

		if self.SetIDTime then
			self:SetIDTime(CurTime() + self.IDDuration)
		end
		
		owner:Set_SCPPersonaC(ent.Data.class)
		owner:Set_SCPPersonaT(ent.Data.team)
		PlayerMessage("tailor_success", owner)
		
		-- Применяем эффект маскировки с визуальным таймером
		owner:ApplyEffect("clothes_changer_id", self.IDDuration)

		owner:AddTimer("TailorPersona", self.IDDuration, 1, function()
			if IsValid(self) and self.SetIDTime then
				self:SetIDTime(0)
			end
			if IsValid(owner) then
				owner:Set_SCPPersonaC(owner:SCPClass())
				owner:Set_SCPPersonaT(owner:SCPTeam())
				PlayerMessage("tailor_end", owner)
				
				-- Удаляем эффект маскировки
				owner:RemoveEffect("clothes_changer_id")
			end
		end)
	end)
end

if CLIENT then
	SWEP.LastCD = 0

	local color_ready = Color(125, 225, 125)
	local color_wait = Color(225, 125, 125)

	function SWEP:Think()
		local time = self:GetNextPrimaryFire() - CurTime()
		if self.LastCD > 0 and time <= 0 or self.LastCD <= 0 and time > 0 then
			self:PrintCooldown()
		end
		self.LastCD = time
	end

	function SWEP:PrintCooldown()
		if !IsFirstTimePredicted() then return end

		local time = self:GetNextPrimaryFire() - CurTime()

		local txt, color

		if time <= 0 then
			color = color_ready
			txt = self.Lang.ready or "Ready"
		else
			color = color_wait
			txt = (self.Lang.wait or "Wait") .. " " .. math.ceil(time) .. "s"
		end

		chat.AddText((self.Lang.skill or "Clothes Changer") .. ": ", color, txt)

		-- Проверяем существование метода перед использованием
		if !self.GetIDTime then return end
		
		local id_time = self:GetIDTime()
		
		-- Если время ID не установлено или равно 0, не показываем
		if !id_time or id_time == 0 then return end
		
		local time_id = id_time - CurTime()
		if time_id <= 0 then return end

		chat.AddText((self.Lang.id_time or "ID Time") .. ": ", color_ready, math.ceil(time_id) .. "s")
	end
end