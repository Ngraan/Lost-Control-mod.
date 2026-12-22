AddCSLuaFile()

ENT.Base = "base_entity"
ENT.Type = "anim"
ENT.AutomaticFrameAdvance = true

ENT.Open = false
ENT.Time = 0
ENT.BreakTime = 0

function ENT:SetupDataTables()
	self:NetworkVar("Int", "Fuse")
	self:NetworkVar("Int", "Rating")
	self:NetworkVar("Bool", "IsTemporary") -- Новая переменная для отслеживания временных фьюзов
end

function ENT:Initialize()
	self:SetModel("models/slusher/fuzebox/fuzebox.mdl")

	self:SetSolid(SOLID_VPHYSICS)
	self:SetMoveType(MOVETYPE_NONE)

	if SERVER then
		self:PhysicsInit(SOLID_VPHYSICS)
		self:SetUseType(SIMPLE_USE)
	end

	local phys = self:GetPhysicsObject()
	if IsValid(phys) then
		phys:EnableMotion(false)
	end

	if self:GetFuse() == 0 then
		self:SetBodygroup(1, 1)
	end
	
	self:SetIsTemporary(false)
end

ENT.NextEffect = 0
function ENT:Think()
	local ct = CurTime()

	if self.Time > 0 and self.BreakTime != 0 then
		if self.BreakTime < ct then
			hook.Run("SLCFuseRemoved", self.BoxName)
			
			if self.NextEffect < ct then
				self.NextEffect = ct + SLCRandom(4, 8)

				self:EmitSound("SLC.FuseBox.Disable")

				local effect = EffectData()
				local ang = self:GetAngles()

				effect:SetOrigin(self:GetPos() + ang:Forward() * 4 + ang:Right() * (SLCRandom() < 0.5 and -6.5 or 3.5) + ang:Up() * -3.5)
				effect:SetNormal(ang:Forward())
				effect:SetRadius(1)
				effect:SetMagnitude(2)
				effect:SetScale(2.5)

				util.Effect("ElectricSpark", effect, false, true)
			end
		end
	end

	self:NextThink(ct)
	return true
end

function ENT:Use(activator, caller, use_type, value)
	if !activator:IsPlayer() then return end

	if !self.Open then
		self:ResetSequence(self:LookupSequence("open"))
		self:ResetSequenceInfo()
		self.Open = true

		self:EmitSound("SLC.FuseBox.Open")
	else
		local fuse

		for k, v in pairs(activator:GetWeapons()) do
			if v:IsGroup("fuse") then
				fuse = v
				break
			end
		end

		local isscp = activator:SCPTeam() == TEAM_SCP and !activator:GetSCPHuman()
		local cf = self:GetFuse()

		if cf == 0 and fuse then
			-- Устанавливаем фьюз
			if fuse:GetRating() >= self:GetRating() then
				self:InstallFuse(fuse)
			else
				PlayerMessage("fuserating", activator, true)
			end
		elseif cf != 0 then
			-- Фьюз есть в боксе
			if self.Time > 0 then
				-- Система с таймером (например, автоматическое перегорание)
				PlayerMessage(self.BreakTime < CurTime() and "fusebroken" or "cantremfuse", activator, true)
			else
				-- ВАЖНО: Сначала проверяем временный ли фьюз
				-- Безопасная проверка на существование метода
				local is_temporary = self.GetIsTemporary and self:GetIsTemporary() or false
				
				if is_temporary then
					print("[FUSE BOX] Attempting to remove temporary fuse")
					-- ЛОМАЕМ временный фьюз - он не должен выпасть
					self:BreakTemporaryFuse(activator)
					return -- ВАЖНО: Выходим из функции, чтобы не вызвать RemoveFuse
				else
					-- Обычное извлечение фьюза
					print("[FUSE BOX] Removing regular fuse")
					self:RemoveFuse(activator, fuse or activator:GetFreeInventory() <= 0 or isscp)
				end
			end
		elseif !isscp then
			PlayerMessage("nofuse", activator, true)
		end
	end
end

-- Новый метод для установки временного фьюза
function ENT:InsertTempFuse(temp_fuse)
	if !IsValid(temp_fuse) then return end
	
	print("[FUSE BOX] Installing temporary fuse")
	
	self:SetBodygroup(1, 0)
	self:SetFuse(temp_fuse:GetRating())
	self:SetIsTemporary(true) -- ВАЖНО: Помечаем как временный
	
	-- Удаляем энтити фьюза
	temp_fuse:Remove()

	if self.Time > 0 then
		self.BreakTime = CurTime() + self.Time
	end

	self:EmitSound("SLC.FuseBox.Disable")

	timer.Simple(0.3, function()
		if !IsValid(self) then return end
		self:EmitSound("SLC.FuseBox.Enable")
	end)

	local effect = EffectData()
	local ang = self:GetAngles()

	effect:SetOrigin(self:GetPos() + ang:Forward() * 4 + ang:Right() * (SLCRandom() < 0.5 and -6.5 or 3.5) + ang:Up() * -3.5)
	effect:SetNormal(ang:Forward())
	effect:SetRadius(1)
	effect:SetMagnitude(2)
	effect:SetScale(2.5)

	util.Effect("ElectricSpark", effect, false, true)

	hook.Run("SLCFuseInstalled", self.BoxName)
	
	print("[FUSE BOX] Temporary fuse installed, IsTemporary:", self:GetIsTemporary())
end

-- Новый метод для ломания временного фьюза
function ENT:BreakTemporaryFuse(player)
	print("[FUSE BOX] Breaking temporary fuse")
	
	-- Эффект искр
	local fx = EffectData()
	local ang = self:GetAngles()
	fx:SetOrigin(self:GetPos() + ang:Forward() * 4 + ang:Right() * (SLCRandom() < 0.5 and -6.5 or 3.5) + ang:Up() * -3.5)
	fx:SetMagnitude(3)
	fx:SetScale(3)
	util.Effect("ElectricSpark", fx)
	
	-- Дополнительные искры
	timer.Simple(0.15, function()
		if IsValid(self) then
			local fx2 = EffectData()
			fx2:SetOrigin(self:GetPos() + ang:Forward() * 4)
			fx2:SetMagnitude(2)
			fx2:SetScale(2)
			util.Effect("ElectricSpark", fx2)
		end
	end)
	
	-- Звук ломания
	self:EmitSound("ambient/energy/spark" .. math.random(1, 6) .. ".wav", 75, 80)
	
	timer.Simple(0.2, function()
		if IsValid(self) then
			self:EmitSound("ambient/energy/zap" .. math.random(1, 3) .. ".wav", 75, 90)
		end
	end)
	
	-- Сообщение игроку
	if IsValid(player) then
		PlayerMessage("fuse_repair_broken", player)
	end
	
	-- Убираем фьюз из бокса
	self:SetBodygroup(1, 1)
	self:SetFuse(0)
	self:SetIsTemporary(false)
	
	-- Отключаем бокс
	self:EmitSound("SLC.FuseBox.Disable")
	
	hook.Run("SLCFuseRemoved", self.BoxName)
	
	print("[FUSE BOX] Temporary fuse broken and removed")
end

function ENT:InstallFuse(ent)
	print("[FUSE BOX] Installing regular fuse")
	
	self:SetBodygroup(1, 0)
	self:SetFuse(ent:GetRating())
	self:SetIsTemporary(false) -- Обычный фьюз не временный
	ent:Remove()

	if self.Time > 0 then
		self.BreakTime = CurTime() + self.Time
	end

	self:EmitSound("SLC.FuseBox.Disable")

	timer.Simple(0.3, function()
		if !IsValid(self) then return end
		self:EmitSound("SLC.FuseBox.Enable")
	end)

	local effect = EffectData()
	local ang = self:GetAngles()

	effect:SetOrigin(self:GetPos() + ang:Forward() * 4 + ang:Right() * (SLCRandom() < 0.5 and -6.5 or 3.5) + ang:Up() * -3.5)
	effect:SetNormal(ang:Forward())
	effect:SetRadius(1)
	effect:SetMagnitude(2)
	effect:SetScale(2.5)

	util.Effect("ElectricSpark", effect, false, true)

	hook.Run("SLCFuseInstalled", self.BoxName)
	
	print("[FUSE BOX] Regular fuse installed, IsTemporary:", self:GetIsTemporary())
end

function ENT:RemoveFuse(ply, drop)
	print("[FUSE BOX] Removing fuse, drop:", drop)
	
	if drop then
		local ent = ents.Create("item_slc_fuse")
		if IsValid(ent) then
			local ang = self:GetAngles()
			local forward = ang:Forward()

			ent:SetPos(self:GetPos() + forward * 8)
			ent:SetRating(self:GetFuse())
			ent:SetAngles(ang)
			ent:Spawn()

			ent.Dropped = 0

			local phys = ent:GetPhysicsObject()
			if IsValid(phys) then
				phys:SetVelocity(forward * 150)
			end
		end
	else
		local ent = ply:Give("item_slc_fuse")
		if IsValid(ent) then
			ent:SetRating(self:GetFuse())
		end
	end

	self:SetBodygroup(1, 1)
	self:SetFuse(0)
	self:SetIsTemporary(false)

	self:EmitSound("SLC.FuseBox.Disable")

	local effect = EffectData()
	local ang = self:GetAngles()

	effect:SetOrigin(self:GetPos() + ang:Forward() * 4 + ang:Right() * (SLCRandom() < 0.5 and -6.5 or 3.5) + ang:Up() * -3.5)
	effect:SetNormal(ang:Forward())
	effect:SetRadius(1)
	effect:SetMagnitude(2)
	effect:SetScale(2.5)

	util.Effect("ElectricSpark", effect, false, true)

	hook.Run("SLCFuseRemoved", self.BoxName)
	
	print("[FUSE BOX] Regular fuse removed")
end

local color_label = Color(55, 55, 55)
local color_temp = Color(255, 150, 0) -- Оранжевый цвет для временных фьюзов
local label_offset = Vector(0.75, -1.8, -3.2)

function ENT:Draw()
	self:DrawModel()

	local pos = self:GetPos()
	local ang = self:GetAngles()

	pos = pos + ang:Forward() * label_offset.x + ang:Right() * label_offset.y + ang:Up() * label_offset.z

	local right = -ang:Right()
	local cam_ang = right:AngleEx(right:Cross(ang:Up()))

	cam.Start3D2D(pos, cam_ang, 0.1)
		-- Безопасная проверка временного фьюза
		local is_temp = self.GetIsTemporary and self:GetIsTemporary() or false
		local display_color = is_temp and color_temp or color_label
		local text = self:GetRating() .. "A"
		
		-- Добавляем метку [TEMP] для временных фьюзов
		if is_temp then
			text = "[T] " .. text
		end
		
		draw.SimpleText(text, "SCPHUDSmall", 0, 0, display_color, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	cam.End3D2D()
end

sound.Add({
	name = "SLC.FuseBox.Open",
	volume = 1,
	level = 75,
	sound = "doors/door_screen_move1.wav",
	channel = CHAN_STATIC,
})

sound.Add({
	name = "SLC.FuseBox.Enable",
	volume = 1,
	level = 80,
	sound = "buttons/button1.wav",
	channel = CHAN_STATIC,
})

sound.Add({
	name = "SLC.FuseBox.Disable",
	volume = 1,
	level = 80,
	sound = {
		"ambient/energy/zap1.wav",
		"ambient/energy/zap2.wav",
		"ambient/energy/zap3.wav",
	},
	channel = CHAN_STATIC,
})