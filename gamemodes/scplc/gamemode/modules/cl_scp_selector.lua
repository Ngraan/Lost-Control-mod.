local MATS = {
	blur = Material( "pp/blurscreen" ),
	exit = Material( "slc/hud/exit.png", "smooth" ),
	locked = Material( "slc/hud/upgrades/locked.png", "smooth" ),
}

local COLOR = {
	outline = Color( 150, 150, 150, 100 ),
	outline_hovered = Color( 250, 250, 150, 100 ),
	white = Color( 255, 255, 255, 255 ),
}

local suppress_changer = false

local scpchanger = {}

local CLASS_SELECTOR

local ChangeableSCPs = {
	"SCP023",
	"SCP049",
	"SCP058",
	"SCP066",
	"SCP096",
	"SCP106",
	"SCP173",
	"SCP457",
	"SCP682",
	"SCP8602",
	"SCP939",
	"SCP966",
	"SCP24273",
	"SCP3199",
	"SCPIMP",
	"SCPPINKY",
}

local function addIcon( panel, scp, height )
	local button = vgui.Create( "DButton", panel )
	button:Dock( TOP )
	button:DockMargin( 5, 5, 5, 5 )
	button:SetTall( height )
	button:SetWidth( height )
	button:SetText( "" )

	button.Paint = function( self, pw, ph )
		surface.SetDrawColor( self:IsHovered() and COLOR.outline_hovered or COLOR.outline )
		surface.DrawOutlinedRect( 0, 0, pw, ph )

		local iconSide = 8

		surface.SetDrawColor( COLOR.white )
		surface.SetMaterial( Material( "slc/scp/icons/"..scp..".png" ) )
		surface.DrawTexturedRect( iconSide / 2, iconSide / 2, height - iconSide, height - iconSide )

		draw.Text{
			text = LANG.CLASSES[scp],
			pos = { height + 8, ph * 0.5 },
			font = "SCPHUDMedium",
			color = COLOR.white,
			xalign = TEXT_ALIGN_LEFT,
			yalign = TEXT_ALIGN_CENTER,
		}
	end

	button.DoClick = function(self)
		CLASS_SELECTOR:Close()

		net.Start("ChangerSCP")
			net.WriteString(scp)
		net.SendToServer()
	end
end

local function openSelector()
	local ply = LocalPlayer()
	if !ply.playermeta then return end

	local mult = 0.95

	local w, h = ScrW() * mult, ScrH() * mult

	local window = vgui.Create( "DFrame" )
	CLASS_SELECTOR = window

	window:SetSize( w * 0.2, h * 0.8 )
	window:SetTitle( "" )
	window:ShowCloseButton( false )
	window:SetDraggable( false )
	window:Center()
	window:MakePopup()
	window.Paint = function( self, pw, ph )
		surface.SetDrawColor( 0, 0, 0, 150 )
		surface.DrawRect( 0, 0, pw, ph )

		draw.Text{
			text = LANG.scpchanger,
			pos = { pw * 0.01, ph * 0.02 },
			font = "SCPHUDMedium",
			color = COLOR.white,
			xalign = TEXT_ALIGN_LEFT,
			yalign = TEXT_ALIGN_CENTER,
		}
	end

	window.OnKeyCodePressed = function( this, code )
		if code == GetBindButton( "scpselector_button" ) then
			suppress_changer = true
			this:Close()
		end
	end

	local classselect = vgui.Create( "DScrollPanel", window )
	classselect:Dock( FILL )
	classselect:DockMargin( 2, 2, 2, 2 )
	classselect.Paint = function( self, pw, ph )
		surface.SetDrawColor( COLOR.outline )
		surface.DrawOutlinedRect( 0, 0, pw, ph )
	end
	classselect:GetVBar():SetWide( 0 )

	scpchanger.panel = classselect:GetCanvas()

	for k, v in pairs( scpchanger.panel:GetChildren() ) do
		if IsValid( v ) then
			v:Remove()
		end
	end

	for _, v in pairs( ChangeableSCPs ) do
		addIcon( scpchanger.panel, v, h * 0.1 )
	end

	local exit_b = vgui.Create( "DButton", window )
	exit_b:SetSize( w * 0.02, h * 0.02 )
	exit_b:AlignRight( w * 0.003 )
	exit_b:AlignTop( h * 0.0075 )
	exit_b:SetText( "" )
	exit_b.Paint = function( self, pw, ph )
		draw.RoundedBox( 6, 0, 0, pw, ph, Color( 255, 0, 0, 150 ) )

		surface.SetDrawColor( COLOR.white )
		surface.SetMaterial( MATS.exit )
		surface.DrawTexturedRect( pw * 0.5 - h * 0.008, ph * 0.5 - h * 0.007, h * 0.0175, h * 0.0175 )
	end

	exit_b.DoClick = function( self )
		window:Close()
	end
end

function OpenSCPSelector()
	if suppress_changer then
		suppress_changer = false
		return
	end

	if IsValid( CLASS_SELECTOR ) then CLASS_SELECTOR:Close() end

	openSelector()
end