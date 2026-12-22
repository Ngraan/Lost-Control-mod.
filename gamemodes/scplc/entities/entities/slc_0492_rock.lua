AddCSLuaFile()

ENT.Type 			= "anim"  
ENT.Base 			= "base_anim"

ENT.Speed = 20
ENT.Gravity = Vector( 0, 0, 10 )

function ENT:Initialize()
	self.DieTime = CurTime() + 5

	self:SetModel( "models/props_debris/concrete_chunk03a.mdl" )
	
	if SERVER then
		self:PhysicsInit( SOLID_VPHYSICS )
		self:SetMoveType( MOVETYPE_NONE )
		self:SetSolid( SOLID_VPHYSICS )
		self:SetCollisionGroup( COLLISION_GROUP_PROJECTILE )
	end

	self.Velocity = self:GetAngles():Forward() * self.Speed
	self:SetModelScale( 1.5, 0 )
end

function ENT:Think()
	local ct = CurTime()
	local pos = self:GetPos()

	if SERVER then
		if self.DieTime <= ct then
			self:Remove()
			return
		end

		local filter = SCPTeams.GetPlayersByTeam( TEAM_SCP )
		filter[#filter + 1] = self
		
		local hull_size = 5
		local trace = util.TraceHull( {
			start = pos,
			endpos = pos + self.Velocity,
			mask = MASK_SHOT,
			filter = filter,
			mins = Vector( -hull_size, -hull_size, -hull_size ),
			maxs = Vector( hull_size, hull_size, hull_size ),
		} )

		if trace.Hit then
			self:EmitSound( "physics/concrete/concrete_break" .. math.random(2,3) .. ".wav" )
			self:OnHit( trace )
			self:Remove()

			return
		end

		self:SetPos( pos + self.Velocity )
		self:SetAngles( self:GetAngles() + Angle( 5, 3, 2 ) )
		self.Velocity = self.Velocity - self.Gravity * FrameTime()
	end

	self:NextThink( ct )
	return true
end

function ENT:OnHit( trace )
	
end

function ENT:Draw()
	self:DrawModel()
end