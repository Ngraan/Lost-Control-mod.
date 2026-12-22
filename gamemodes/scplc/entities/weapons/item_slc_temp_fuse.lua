SWEP.Base = "item_slc_fuse"
SWEP.Language = "TEMP_FUSE"

SWEP.Selectable = false
SWEP.CanDrop = false

function SWEP:Initialize()
	self:CallBaseClass("Initialize")
	
	if CLIENT then
		self.OrigName = self.PrintName
		self.PrintName = "[TEMP] " .. self.OrigName .. " " .. self:GetRating() .. "A"
	end
	
	--makeing it temporary
	self.IsTemporary = true
end

function SWEP:Equip()
	if CLIENT then
		self.PrintName = "[TEMP] " .. self.OrigName .. " " .. self:GetRating() .. "A"
	end
end

function SWEP:CanPickup()
	return false
end

if SERVER then
	function SWEP:OnRemoveFromBox(box, player)
		local fx = EffectData()
		fx:SetOrigin(box:GetPos())
		fx:SetMagnitude(2)
		fx:SetScale(2)
		util.Effect("ElectricSpark", fx)
		
		box:EmitSound("ambient/energy/spark" .. math.random(1, 6) .. ".wav", 75, 80)
		
		if IsValid(player) then
			PlayerMessage("fuse_repair_broken", player)
		end
		--deleting
		timer.Simple(0.1, function()
			if IsValid(self) then
				self:Remove()
			end
		end)
		
		return true
	end
end