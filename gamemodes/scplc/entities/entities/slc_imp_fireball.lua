AddCSLuaFile()

ENT.Type = "anim"  
ENT.Base = "base_anim"

ENT.Speed = 18
ENT.Size = 1
ENT.Gravity = Vector( 0, 0, 0 )
ENT.BurnDuration = 5
ENT.BurnDamage = 3

-- Вспомогательная функция для проверки огнеупорной защиты
local function HasFireProtection( ent )
	local vest_id = ent:GetVest()
	if vest_id and vest_id > 0 then
		local vest_data = VEST.GetData( vest_id )
		if vest_data and vest_data.damage and vest_data.damage[DMG_BURN] and vest_data.damage[DMG_BURN] <= 0.2 then
			return true
		end
	end
	return false
end
 
function ENT:SetupDataTables()
	self:AddNetworkVar( "Size", "Float" )
end

function ENT:Initialize()
	self.DieTime = CurTime() + 8
	self.CreationTime = CurTime()

	self:SetModel( "models/hunter/plates/plate.mdl" )

	if SERVER then
		self:PhysicsInit( SOLID_NONE )
		self:SetMoveType( MOVETYPE_NONE )
		
		self:EmitSound( "ambient/fire/fire_med_loop1.wav", 70, 130 )
	end

	self.Velocity = self:GetAngles():Forward() * self.Speed
	
	if CLIENT then
		local dlight = DynamicLight( self:EntIndex() )
		if dlight then
			dlight.pos = self:GetPos()
			dlight.r = 255
			dlight.g = 100
			dlight.b = 0
			dlight.brightness = 2
			dlight.decay = 1000
			dlight.size = 128 * self:GetSize()
			dlight.dietime = CurTime() + 0.1
		end
	end
end

function ENT:Think()
	local ct = CurTime()
	local pos = self:GetPos()

	if SERVER then
		if self.DieTime <= ct then
			self:Explode()
			return
		end

		local hull_size = 5 * self:GetSize()

		local filter = SCPTeams.GetPlayersByTeam( TEAM_SCP )
		filter[#filter + 1] = self

		local trace = util.TraceHull( {
			start = pos,
			endpos = pos + self.Velocity,
			mask = MASK_SHOT,
			filter = filter,
			mins = Vector( -hull_size, -hull_size, -hull_size ),
			maxs = Vector( hull_size, hull_size, hull_size ),
		} )

		if trace.Hit then
			self:OnHit( trace )
			return
		end

		self:SetPos( pos + self.Velocity )
	end

	self:NextThink( ct )
	return true
end

function ENT:OnHit( trace )
	if !IsValid( self ) then return end
	
	local effectdata = EffectData()
	effectdata:SetOrigin( trace.HitPos )
	effectdata:SetNormal( trace.HitNormal )
	effectdata:SetRadius( self:GetSize() )
	util.Effect( "slc_imp_fireball_impact", effectdata, true, true )
	
	self:EmitSound( "weapons/physcannon/energy_sing_explosion2.wav", 75, 100 )
	
	local ent = trace.Entity
	if IsValid( ent ) and ent:IsPlayer() then
		local owner = self:GetOwner()
		if IsValid( owner ) then
			local wep = owner:GetSCPWeapon()
			if IsValid( wep ) and wep:CanTargetPlayer( ent ) then
				local dmg = 35 * self:GetSize()
				
				SuppressHostEvents( NULL )
				ent:TakeDamage( dmg, owner, owner )
				SuppressHostEvents( owner )
				
				-- Поджигаем цель (проверка хазмата И fire костюма)
				if !ent:CheckHazmat( 50 ) and !HasFireProtection( ent ) then
					if !ent:IsOnFire() then
						ent:Ignite( self.BurnDuration, 0 )
					end
					ent:ApplyEffect( "burn", owner, self.BurnDamage )
				end
			end
		end
	end
	
	-- Урон по области
	if SERVER then
		local splash_radius = 80 * self:GetSize()
		local owner = self:GetOwner()
		
		for i, v in ipairs( player.GetAll() ) do
			if v == ent then continue end
			
			local dist = v:GetPos():Distance( trace.HitPos )
			if dist > splash_radius then continue end
			
			if IsValid( owner ) then
				local wep = owner:GetSCPWeapon()
				if IsValid( wep ) and wep:CanTargetPlayer( v ) then
					local splash_dmg = ( 15 * self:GetSize() ) * ( 1 - dist / splash_radius )
					
					SuppressHostEvents( NULL )
					v:TakeDamage( splash_dmg, owner, owner )
					SuppressHostEvents( owner )
					
					-- Шанс поджечь от splash урона
					if math.random() > 0.5 and !v:CheckHazmat( 30 ) and !HasFireProtection( v ) then
						if !v:IsOnFire() then
							v:Ignite( self.BurnDuration * 0.5, 0 )
						end
						v:ApplyEffect( "burn", owner, self.BurnDamage * 0.5 )
					end
				end
			end
		end
	end
	
	util.Decal( "Scorch", trace.HitPos + trace.HitNormal * 5, trace.HitPos - trace.HitNormal * 5 )
	
	self:Remove()
end

function ENT:Explode()
	if !IsValid( self ) then return end
	
	local pos = self:GetPos()
	
	local effectdata = EffectData()
	effectdata:SetOrigin( pos )
	util.Effect( "slc_imp_fireball_fizzle", effectdata, true, true )
	
	self:EmitSound( "ambient/fire/gascan_ignite1.wav", 65, 150 )
	
	self:Remove()
end

function ENT:Draw()
	local pos = self:GetPos()
	local size = self:GetSize()
	local emitter = ParticleEmitter( pos, false )
	
	-- Основной файрбол
	for i = 1, 2 do
		local particle = emitter:Add( "effects/fire_cloud" .. math.random(1, 2), pos )
		if particle then
			particle:SetDieTime( 0.3 )
			particle:SetStartAlpha( 200 )
			particle:SetEndAlpha( 0 )
			particle:SetStartSize( 12 * size )
			particle:SetEndSize( 20 * size )
			particle:SetRoll( math.random() * math.pi * 2 )
			particle:SetRollDelta( math.random() * 0.4 - 0.2 )
			particle:SetColor( 255, math.random( 80, 120 ), 0 )
		end
	end
	
	-- След огня
	local trail = emitter:Add( "particle/particle_smokegrenade", pos - self.Velocity:GetNormalized() * 5 )
	if trail then
		trail:SetDieTime( 0.5 )
		trail:SetStartAlpha( 150 )
		trail:SetEndAlpha( 0 )
		trail:SetStartSize( 8 * size )
		trail:SetEndSize( 15 * size )
		trail:SetRoll( math.random() * math.pi * 2 )
		trail:SetColor( 255, 100, 0 )
		trail:SetGravity( Vector( 0, 0, 20 ) )
	end

	emitter:Finish()
	
	local dlight = DynamicLight( self:EntIndex() )
	if dlight then
		dlight.pos = pos
		dlight.r = 255
		dlight.g = 100
		dlight.b = 0
		dlight.brightness = 2
		dlight.decay = 1000
		dlight.size = 128 * size
		dlight.dietime = CurTime() + 0.1
	end
end

function ENT:OnRemove()
	if SERVER then
		self:StopSound( "ambient/fire/fire_med_loop1.wav" )
	end
end

function ENT:SetSpeed( speed )
	self.Speed = speed
end

function ENT:SetBurnDuration( dur )
	self.BurnDuration = dur
end

function ENT:SetBurnDamage( dmg )
	self.BurnDamage = dmg
end

-- Эффект попадания файрбола
if CLIENT then
	local EFFECT = {}
	
	function EFFECT:Init( data )
		local pos = data:GetOrigin()
		local normal = data:GetNormal()
		local size = data:GetRadius()
		
		local emitter = ParticleEmitter( pos, false )
		
		-- Взрыв огня
		for i = 1, 15 * size do
			local particle = emitter:Add( "effects/fire_cloud" .. math.random(1, 2), pos )
			if particle then
				local vel = VectorRand() * math.random( 50, 150 ) + normal * 100
				
				particle:SetVelocity( vel )
				particle:SetDieTime( math.random( 0.5, 1.0 ) )
				particle:SetStartAlpha( 255 )
				particle:SetEndAlpha( 0 )
				particle:SetStartSize( 15 * size )
				particle:SetEndSize( 30 * size )
				particle:SetRoll( math.random() * math.pi * 2 )
				particle:SetRollDelta( math.random() * 0.5 - 0.25 )
				particle:SetColor( 255, math.random( 50, 150 ), 0 )
				particle:SetGravity( Vector( 0, 0, 50 ) )
				particle:SetAirResistance( 100 )
			end
		end
		
		-- Искры
		for i = 1, 8 * size do
			local particle = emitter:Add( "effects/spark", pos )
			if particle then
				local vel = VectorRand() * math.random( 100, 300 )
				
				particle:SetVelocity( vel )
				particle:SetDieTime( math.random( 0.3, 0.8 ) )
				particle:SetStartAlpha( 255 )
				particle:SetEndAlpha( 0 )
				particle:SetStartSize( 2 )
				particle:SetEndSize( 0 )
				particle:SetColor( 255, 200, 100 )
				particle:SetGravity( Vector( 0, 0, -600 ) )
			end
		end
		
		-- Дым
		for i = 1, 5 * size do
			local particle = emitter:Add( "particle/particle_smokegrenade", pos )
			if particle then
				local vel = VectorRand() * math.random( 20, 60 ) + normal * 50
				
				particle:SetVelocity( vel )
				particle:SetDieTime( math.random( 1.0, 2.0 ) )
				particle:SetStartAlpha( 100 )
				particle:SetEndAlpha( 0 )
				particle:SetStartSize( 20 * size )
				particle:SetEndSize( 50 * size )
				particle:SetRoll( math.random() * math.pi * 2 )
				particle:SetRollDelta( math.random() * 0.2 - 0.1 )
				particle:SetColor( 60, 60, 60 )
				particle:SetGravity( Vector( 0, 0, 50 ) )
				particle:SetAirResistance( 200 )
			end
		end
		
		emitter:Finish()
		
		local dlight = DynamicLight( 0 )
		if dlight then
			dlight.pos = pos
			dlight.r = 255
			dlight.g = 150
			dlight.b = 0
			dlight.brightness = 4
			dlight.decay = 2000
			dlight.size = 256 * size
			dlight.dietime = CurTime() + 0.3
		end
	end
	
	function EFFECT:Think()
		return false
	end
	
	function EFFECT:Render()
	end
	
	effects.Register( EFFECT, "slc_imp_fireball_impact" )
	
	-- Эффект исчезновения
	local EFFECT2 = {}
	
	function EFFECT2:Init( data )
		local pos = data:GetOrigin()
		local emitter = ParticleEmitter( pos, false )
		
		for i = 1, 8 do
			local particle = emitter:Add( "particle/particle_smokegrenade", pos )
			if particle then
				particle:SetVelocity( VectorRand() * 30 )
				particle:SetDieTime( 0.8 )
				particle:SetStartAlpha( 150 )
				particle:SetEndAlpha( 0 )
				particle:SetStartSize( 15 )
				particle:SetEndSize( 25 )
				particle:SetColor( 80, 80, 80 )
				particle:SetGravity( Vector( 0, 0, 20 ) )
			end
		end
		
		emitter:Finish()
	end
	
	function EFFECT2:Think()
		return false
	end
	
	function EFFECT2:Render()
	end
	
	effects.Register( EFFECT2, "slc_imp_fireball_fizzle" )
end