if CLIENT then
    local matname = "knife_flip"

	local materialtable = {
        ["$basetexture"] = "models/knifes/knife_flip",
        ["$phongexponenttexture"] = "models/knifes/knife_flip_exponent",
        ["$phong"] = "1",
        ["$phongboost"] = "6",
        ["$phongalbedoboost"] = "16",
        ["$phongfresnelranges"] = "[0.15 0.55 1]",
        ["$envmap"] = "env_cubemap",
        ["$envmapfresnel"] = "0.3",
        ["$envmaptint"] = "[0.01 0.01 0.01]",
        ["$basealphaenvmapmask"] = "1"
    }

    CreateMaterial(matname, "VertexLitGeneric", materialtable)

    SWEP.PaintMaterial = "!" .. matname
end


SWEP.Base 				= "item_slc_base"
SWEP.Language 			= "UBICA_KNIFE"

SWEP.ViewModel 			= "models/weapons/flip/v_csgo_flip.mdl"
SWEP.WorldModel 		= "models/weapons/flip/w_csgo_flip.mdl"
SWEP.UseHands 			= true
SWEP.PaintMaterial = "!knife_flip"

SWEP.Droppable 	= false


function SWEP:DrawWorldModel()
    if self.PaintMaterial then
        self:SetMaterial(self.PaintMaterial or nil)
    else
        self:SetSkin(self.SkinIndex or self:GetSkin() or 0)
    end
    self:DrawModel()
end

function SWEP:PreDrawViewModel(vm, weapon, ply)
    if not (IsValid(vm) and IsValid(weapon)) then return end

    if weapon.PaintMaterial then
        vm:SetMaterial(weapon.PaintMaterial or nil)
        vm:SetSkin(0)
    elseif weapon.SkinIndex then
        vm:SetMaterial(nil)
        vm:SetSkin(weapon.SkinIndex or vm:GetSkin() or 0)
    else
        vm:SetMaterial(vm:GetMaterial() or nil)
        vm:SetSkin(vm:GetSkin() or 0)
    end
end

function SWEP:PostDrawViewModel(vm, weapon, ply)
	if IsValid(vm) then
		vm:SetMaterial(nil) -- сбрасываем материал после отрисовки
	end
end


SWEP.HoldType 			= "knife"

SWEP.Primary.Automatic = true

SWEP.Group				= "melee"

SWEP.AttackSpeed 		= 1.4
SWEP.AttackDamage 		= 250
SWEP.StrongAttackDamage = 250
SWEP.Hits 				= 1

if CLIENT then
	SWEP.WepSelectIcon = Material( "vgui/hud/flip_knife.png" )
	SWEP.SelectColor = Color( 255, 255, 255)
end

function SWEP:SetupDataTables()	
	self:AddNetworkVar( "NextIdle", "Float" )
	self:AddNetworkVar( "ComboTime", "Float" )

	self:AddNetworkVar( "Hits", "Int" )
	self:AddNetworkVar( "Combo", "Int" )

end

function SWEP:Initialize()
	self:SetHoldType( self.HoldType )
	self:InitializeLanguage()

	self:SetHits( self.Hits )
end

function SWEP:Think()
	self:SwingThink()

	local vm = self:GetOwner():GetViewModel()
	local ct = CurTime()
	local idle = self:GetNextIdle()

	if idle < ct then
		vm:SendViewModelMatchingSequence( vm:SelectWeightedSequence( ACT_VM_IDLE ) )
		self:SetNextIdle( ct + vm:SequenceDuration() / vm:GetPlaybackRate() )
	end
end

function SWEP:Deploy()
	local vm = self:GetOwner():GetViewModel()
	vm:SendViewModelMatchingSequence( vm:SelectWeightedSequence( ACT_VM_DRAW ) )
	vm:SetPlaybackRate( 1 )

	local dur = vm:SequenceDuration() / vm:GetPlaybackRate()
	self:SetNextPrimaryFire( CurTime() + dur )
	self:SetNextIdle( CurTime() + dur )

	self:EmitSound( "knifes/knife_deploy" .. math.random(1,2) .. ".wav" ) ---csgo_knife/knife_deploy.wav

	return true
end

function SWEP:Holster()
	return true
end

local paths = {
	[3] = {
		Vector( 0, -4, 6 ),
		Vector( 0, 4, -10 ),
		25,
		-25,
	},
	[4] = {
		Vector( 0, 4, 6 ),
		Vector( 0, -4, -10 ),
		-25,
		25,
	},
	[5] = {
		Vector( 0, 4, 0 ),
		Vector( 25, 4, 0 ),
		0,
		0,
	},
}

local mins, maxs = Vector( -2, -2, -2 ), Vector( 2, 2, 2 )
local str_mins, str_maxs = Vector( -4, -4, -4 ), Vector( 4, 4, 4 )

function SWEP:PrimaryAttack()
	local ct = CurTime()
	local owner = self:GetOwner()

	owner:SetAnimation( PLAYER_ATTACK1 )

	local combo = self:GetCombo()
	if combo > 0 and self:GetComboTime() < ct then
		combo = 0
	end

	local seq = combo + 3
	local strong = seq == 5

	local vm = owner:GetViewModel()
	vm:SendViewModelMatchingSequence( seq )
	vm:SetPlaybackRate( self.AttackSpeed )

	local dur = vm:SequenceDuration() / self.AttackSpeed
	self:SetNextPrimaryFire( ct + dur + 0.1 )
	self:SetNextIdle( ct + dur )
	
	self:SetCombo( ( combo + 1 ) % 3 )
	self:SetComboTime( ct + dur + 0.75 )

	local ent_filter = {}
	local path = paths[seq]
	self:SwingAttack( {
		path_start = path[1],
		path_end = path[2],
		fov_start = path[3],
		fov_end = path[4],
		delay = dur * 0.3,
		duration = dur * 0.1,
		num = 6,
		distance = strong and 70 or 70,
		mins = strong and str_mins or mins,
		maxs = strong and str_maxs or maxs,
		on_start = function()
			self:EmitSound( "knifes/knife_slash" .. math.random(1,2) .. ".wav" )
		end,
		callback = function( tr, num )
			local ent = tr.Entity
			if IsValid( ent ) then
				if ent_filter[ent] then return end
				ent_filter[ent] = true
				
				if ent:IsPlayer() then
					self:EmitSound( "knifes/knife_hit_flesh" .. math.random(1,2,3,4) .. ".wav" ) ---csgo_knife/knife_stab.wav

					local eff = EffectData()
					eff:SetOrigin( tr.HitPos )
					eff:SetNormal( tr.HitNormal )
					util.Effect( "BloodImpact", eff )
				else
					self:EmitSound( "knifes/knife_hit_0" .. matj.random(1,2,3,4,5) .. ".wav" ) --- csgo_knife/knife_hit_01.wav
				end

				if SERVER then
					local dmg = DamageInfo()

					dmg:SetAttacker( owner )
					dmg:SetInflictor( self )

					dmg:SetDamage( strong and self.StrongAttackDamage or self.AttackDamage )
					dmg:SetDamageType( DMG_SLASH )

					SuppressHostEvents( NULL )
					ent:TakeDamageInfo( dmg )
					SuppressHostEvents( owner )
				end

				if num > 0 then
					local hits = self:GetHits() - 1
					self:SetHits( hits )

					if hits <= 0 then
						self:DestroyWeapon( tr.HitPos )
						return true
					end
				end

				return strong
			elseif tr.Hit then
				self:EmitSound( "knifes/knife_hit_0" .. math.random(1,2,3,4,5) .. ".wav" ) ---csgo_knife/knife_hit_01.wav

				if num > 0 then
					local hits = self:GetHits() - 1
					self:SetHits( hits )

					if hits <= 0 then
						self:DestroyWeapon( tr.HitPos )
						return true
					end
				end

				self:SetNextIdle( CurTime() )

				return true, !strong and num < 3 and {
					distance = 60,
					bounds = 1.5,
				}
			end
		end
	} )
end

function SWEP:SecondaryAttack()

end

function SWEP:DestroyWeapon( pos )
	self:EmitSound( "knifes/knife_broke.wav" )

	if CLIENT then
		local eff = EffectData()
		eff:SetOrigin( pos )
		eff:SetNormal( -self:GetOwner():GetAimVector() )
		util.Effect( "MetalSpark", eff )
	else
		self:Remove()
	end
end

MarkAsWeapon( "weapon_slc_ubica_knife1" )