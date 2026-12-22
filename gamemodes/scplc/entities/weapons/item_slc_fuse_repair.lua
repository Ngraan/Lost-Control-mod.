SWEP.Base = "item_slc_holster"
SWEP.Language = "FUSE_REPAIR"

SWEP.RepairDuration = 5
SWEP.FuseRating = 30
SWEP.Cooldown = 120

function SWEP:SetupDataTables()
	self:CallBaseClass("SetupDataTables")
	
	self:AddNetworkVar("NextRepair", "Float")
	self:AddNetworkVar("BoxesRepaired", "Int")
	self:AddNetworkVar("IsRepairing", "Bool")
end

function SWEP:Initialize()
	self:CallBaseClass("Initialize")
	self:SetNextRepair(0)
	self:SetBoxesRepaired(0)
	self:SetIsRepairing(false)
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
	print("[FUSE REPAIR] PrimaryAttack called") -- DEBUG
	
	if ROUND.preparing or ROUND.post then 
		print("[FUSE REPAIR] Round is preparing or post")
		return 
	end
	
	if self:GetIsRepairing() then 
		print("[FUSE REPAIR] Already repairing")
		return 
	end
	
	local owner = self:GetOwner()
	if !IsValid(owner) then 
		print("[FUSE REPAIR] No valid owner")
		return 
	end
	
	local next_repair = self:GetNextRepair()
	print("[FUSE REPAIR] NextRepair:", next_repair, "CurTime:", CurTime())
	
	if CurTime() < next_repair then
		if CLIENT then
			PlayerMessage("fuse_repair_wait", owner)
		end
		print("[FUSE REPAIR] On cooldown")
		return
	end
	
	if CLIENT then 
		print("[FUSE REPAIR] Client side, returning")
		return 
	end
	
	-- SERVER ONLY
	local start = owner:GetShootPos()
	local tr = util.TraceLine({
		start = start,
		endpos = start + owner:GetAimVector() * 80,
		filter = owner,
		mask = MASK_SOLID,
	})
	
	print("[FUSE REPAIR] Trace hit:", tr.Hit)
	if tr.Hit and IsValid(tr.Entity) then
		print("[FUSE REPAIR] Hit entity:", tr.Entity:GetClass())
	end
	
	if !tr.Hit then 
		print("[FUSE REPAIR] Trace didn't hit anything")
		return 
	end
	
	local ent = tr.Entity
	
	if !IsValid(ent) then
		print("[FUSE REPAIR] Invalid entity")
		return
	end
	
	if ent:GetClass() != "slc_fuse_box" then 
		PlayerMessage("fuse_repair_invalid", owner)
		print("[FUSE REPAIR] Not a fuse box, class:", ent:GetClass())
		return 
	end
	
	local current_fuse = ent:GetFuse()
	print("[FUSE REPAIR] Fuse box found, current fuse:", current_fuse)
	
	if current_fuse and current_fuse > 0 then
		PlayerMessage("fuse_repair_has_fuse", owner)
		print("[FUSE REPAIR] Box already has fuse")
		return
	end
	
	local target_box = ent
	
	print("[FUSE REPAIR] Starting repair task")
	self:SetIsRepairing(true)
	owner:EmitSound("ambient/energy/spark"..math.random(1,6)..".wav", 75, 100)
	
	owner:StartSLCTask("fuse_repair", self.RepairDuration, function(ply)
		return IsValid(self) and IsValid(target_box) and owner:KeyDown(IN_ATTACK)
	end, {
		name = "lang:WEAPONS.FUSE_REPAIR.progress",
		c2 = Color(255, 210, 0)
	}, bit.bor(IN_ATTACK, CAMERA_MASK)):Then(function()
		print("[FUSE REPAIR] Task completed")
		
		if !IsValid(target_box) or !IsValid(owner) or !IsValid(self) then 
			print("[FUSE REPAIR] Entities invalid after task")
			return 
		end
		
		self:SetIsRepairing(false)
		
		-- Создаём временный фьюз
		local temp_fuse = ents.Create("item_slc_temp_fuse")
		
		-- Если временного фьюза нет, используем обычный
		if !temp_fuse or !IsValid(temp_fuse) then
			print("[FUSE REPAIR] Creating regular fuse instead")
			temp_fuse = ents.Create("item_slc_fuse")
		end
		
		if !IsValid(temp_fuse) then 
			print("[FUSE REPAIR] Failed to create fuse entity")
			return 
		end
		
		print("[FUSE REPAIR] Spawning fuse")
		temp_fuse:SetPos(target_box:GetPos())
		temp_fuse:Spawn()
		temp_fuse:SetRating(self.FuseRating)
		temp_fuse.IsTemporary = true
		
		-- Проверяем есть ли метод InsertTempFuse, если нет - используем обычный
		if target_box.InsertTempFuse then
			print("[FUSE REPAIR] Using InsertTempFuse")
			target_box:InsertTempFuse(temp_fuse)
		else
			print("[FUSE REPAIR] Using regular InstallFuse")
			target_box:InstallFuse(temp_fuse)
			target_box:SetIsTemporary(true)
		end
		
		self:SetBoxesRepaired(self:GetBoxesRepaired() + 1)
		self:SetNextRepair(CurTime() + self.Cooldown)
		
		owner:ApplyEffect("fuse_repair_cooldown")
		
		owner:EmitSound("ambient/energy/newspark"..math.random(1,11)..".wav", 75, 100)
		timer.Simple(0.3, function()
			if IsValid(owner) then
				owner:EmitSound("buttons/button9.wav", 75, 120)
			end
		end)
		
		local effectdata = EffectData()
		effectdata:SetOrigin(target_box:GetPos())
		effectdata:SetMagnitude(2)
		effectdata:SetScale(2)
		util.Effect("ElectricSpark", effectdata)
		
		net.Start("SLCFuseRepairMessage")
		net.WriteInt(self:GetBoxesRepaired(), 16)
		net.Send(owner)
		
		print("[FUSE REPAIR] Repair complete!")
	end):Catch(function()
		print("[FUSE REPAIR] Task cancelled")
		if IsValid(self) then
			self:SetIsRepairing(false)
		end
	end)
end

-- Добавляем Think для отладки
function SWEP:Think()
	if SERVER and self:GetOwner():KeyDown(IN_ATTACK) then
		-- print("[FUSE REPAIR] Think: Attack key is down") -- Закомментируй это после отладки, спамит в консоль
	end
end

if SERVER then
	util.AddNetworkString("SLCFuseRepairMessage")
end

if CLIENT then
	SWEP.LastCD = 0
	
	local color_ready = Color(255, 210, 0)
	local color_wait = Color(225, 125, 125)
	local color_success = Color(255, 210, 0)
	
	net.Receive("SLCFuseRepairMessage", function()
		local boxes = net.ReadInt(16)
		
		local lang_table = LANG.WEAPONS and LANG.WEAPONS.FUSE_REPAIR or {}
		local msg = lang_table.repaired_message or "Fuse boxes repaired: %d"
		
		chat.AddText(color_success, string.format(msg, boxes))
	end)
	
	function SWEP:Think()
		local time = self:GetNextRepair() - CurTime()
		if self.LastCD > 0 and time <= 0 then
			self:PrintStatus()
		end
		self.LastCD = time
	end
	
	function SWEP:PrintStatus()
		if !IsFirstTimePredicted() then return end
		
		local time = self:GetNextRepair() - CurTime()
		
		local txt, color
		
		if time <= 0 then
			color = color_ready
			txt = self.Lang.ready or "Ready"
		else
			color = color_wait
			txt = (self.Lang.wait or "Wait") .. " " .. math.ceil(time) .. "s"
		end
		
		chat.AddText((self.Lang.skill or "Fuse Repair") .. ": ", color, txt)
	end
end