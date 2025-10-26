SWEP.Base = "item_slc_holster"
SWEP.Language = "CORPSE_EATER"

SWEP.EatDuration = 5 -- Длительность поедания в секундах
SWEP.HealAmount = 100 -- Количество HP за труп
SWEP.MaxHealth = 300 -- Максимальное здоровье
SWEP.Cooldown = 30 -- Кулдаун между использованиями

function SWEP:SetupDataTables()
	self:CallBaseClass("SetupDataTables")
	
	self:AddNetworkVar("NextEat", "Float")
	self:AddNetworkVar("CorpsesEaten", "Int")
end

function SWEP:Initialize()
	self:CallBaseClass("Initialize")
	self:SetNextEat(0)
	self:SetCorpsesEaten(0)
end

function SWEP:PrimaryAttack()
	if ROUND.preparing or ROUND.post then return end
	
	local owner = self:GetOwner()
	if !IsValid(owner) then return end
	
	-- Проверка кулдауна
	if CurTime() < self:GetNextEat() then
		if CLIENT then
			local time_left = math.ceil(self:GetNextEat() - CurTime())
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
	
	-- Проверяем, что это рагдолл
	if !IsValid(ent) or ent:GetClass() != "prop_ragdoll" then 
		PlayerMessage("corpse_invalid", owner)
		return 
	end
	
	-- Проверяем, что это не SCP труп
	if ent.Data and ent.Data.team == TEAM_SCP then
		PlayerMessage("corpse_invalid_scp", owner)
		return
	end
	
	-- Проверяем, не съеден ли уже этот труп
	if ent.CorpseEaten then
		PlayerMessage("corpse_invalid", owner)
		return
	end
	
	-- Звук начала поедания (звук атаки барнакла)
	owner:EmitSound("npc/barnacle/barnacle_tongue_pull"..math.random(1,3)..".wav", 75, 100)
	
	-- Начинаем процесс поедания
	owner:StartSLCTask("corpse_eater", self.EatDuration, function(ply)
		return IsValid(self) and IsValid(ent) and owner:KeyDown(IN_ATTACK)
	end, {
		name = "lang:WEAPONS.CORPSE_EATER.progress",
		c2 = Color(215, 45, 45)
	}, bit.bor(IN_ATTACK, CAMERA_MASK)):Then(function()
		if !IsValid(ent) or !IsValid(owner) then return end
		
		-- Помечаем труп как съеденный
		ent.CorpseEaten = true
		
		-- Лечим игрока и увеличиваем максимальное здоровье
		local current_hp = owner:Health()
		local new_hp = math.min(current_hp + self.HealAmount, self.MaxHealth)
		
		-- Устанавливаем новое максимальное здоровье если нужно
		if owner:GetMaxHealth() < self.MaxHealth then
			owner:SetMaxHealth(math.min(owner:GetMaxHealth() + self.HealAmount, self.MaxHealth))
		end
		
		owner:SetHealth(new_hp)
		
		-- Увеличиваем счетчик съеденных трупов
		self:SetCorpsesEaten(self:GetCorpsesEaten() + 1)
		
		-- Устанавливаем кулдаун
		self:SetNextEat(CurTime() + self.Cooldown)
		
		-- Звуки поедания барнакла
		owner:EmitSound("npc/barnacle/barnacle_gulp"..math.random(1,2)..".wav", 75, 100)
		timer.Simple(0.5, function()
			if IsValid(owner) then
				owner:EmitSound("npc/barnacle/barnacle_digesting"..math.random(1,2)..".wav", 75, 100)
			end
		end)
		
		-- Визуальный эффект
		local effectdata = EffectData()
		effectdata:SetOrigin(ent:GetPos())
		effectdata:SetScale(2)
		util.Effect("bloodspray", effectdata)
		
		-- Удаляем или делаем труп прозрачным
		ent:SetColor(Color(255, 255, 255, 50))
		ent:SetRenderMode(RENDERMODE_TRANSALPHA)
		
		-- Полностью удаляем через 2 секунды
		timer.Simple(2, function()
			if IsValid(ent) then
				ent:Remove()
			end
		end)
		
		-- Сообщение игроку с информацией (только одно сообщение со всей инфой)
		net.Start("SLCCorpseEatenMessage")
		net.WriteInt(new_hp, 16)
		net.WriteInt(owner:GetMaxHealth(), 16)
		net.WriteInt(self:GetCorpsesEaten(), 16)
		net.Send(owner)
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
	
	function SWEP:Deploy()
		self:CallBaseClass("Deploy")
		self:PrintStatus()
		return true
	end
	
	function SWEP:Think()
		local time = self:GetNextEat() - CurTime()
		-- Показываем статус только при смене состояния (с кулдауна на готово)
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
			txt = self.Lang.ready
		else
			color = color_wait
			txt = self.Lang.wait.." "..math.ceil(time).."s"
		end
		
		-- Только одна строка со статусом
		chat.AddText(self.Lang.skill..": ", color, txt)
	end
end