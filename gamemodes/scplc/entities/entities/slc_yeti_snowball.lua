AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_anim"

ENT.PrintName = "Yeti Snowball"
ENT.Author = "SCP Lost Control"
ENT.Category = "SCP"

ENT.Spawnable = false
ENT.AdminOnly = false

ENT.Speed = 1500
ENT.Gravity = Vector(0, 0, -50)

function ENT:SetupDataTables()
	self:NetworkVar("Entity", 0, "YetiWeapon")
end

function ENT:Initialize()
	self.DieTime = CurTime() + 10

	if SERVER then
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
end

if SERVER then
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

		-- Фильтр для трассировки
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
					-- Урон
					local base_damage = wep.SnowballDamage or 20
					local damage = base_damage * wep:GetUpgradeMod("snowball_dmg", 1)
					
					ent:TakeDamage(damage, owner, owner)
					
					-- Эффект замедления
					local slow_tier = wep:GetUpgradeMod("snowball_slow", 0)
					if slow_tier > 0 then
						ent:ApplyEffect("cold_slow", slow_tier)
					end
				end
			end
			
			-- Визуальный эффект попадания
			ParticleEffect("ManhackSparks", trace.HitPos, trace.HitNormal:Angle())
			self:EmitSound("physics/body/body_medium_impact_soft" .. math.random(1, 7) .. ".wav", 75, math.random(90, 110))
			
			self:Remove()
			return
		end

		-- Обновляем позицию и скорость
		self:SetPos(pos + self.Velocity * FrameTime())
		self.Velocity = self.Velocity + self.Gravity * FrameTime()

		self:NextThink(ct)
		return true
	end
end

if CLIENT then
	function ENT:Draw()
		self:DrawModel()
		
		local pos = self:GetPos()
		
		-- Частицы следа
		local emitter = ParticleEmitter(pos, false)
		if emitter then
			local particle = emitter:Add("effects/snowflake", pos)
			if particle then
				particle:SetDieTime(0.5)
				particle:SetStartAlpha(200)
				particle:SetEndAlpha(0)
				particle:SetStartSize(8)
				particle:SetEndSize(2)
				particle:SetRoll(math.Rand(0, 360))
				particle:SetRollDelta(math.Rand(-2, 2))
				particle:SetColor(255, 255, 255)
				particle:SetAirResistance(50)
				particle:SetGravity(Vector(0, 0, -20))
			end
			emitter:Finish()
		end
		
		-- Свечение
		local size = 25
		render.SetMaterial(Material("sprites/light_glow02_add"))
		render.DrawSprite(pos, size, size, Color(255, 255, 255, 200))
	end
	
	function ENT:DrawTranslucent()
		self:Draw()
	end
end