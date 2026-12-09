-- GPL-3.0 with additional terms under section 7: README.md, "License".

-- A one-line frame under your portrait, shown only while someone needs a buff of yours: your buff's icon and
-- the player's name in their class color. When that player just buffed you, their buff's icon shows first,
-- greyed, for a short while, which says why they come first. Out of combat only; it hides in a fight.
local _, ns = ...

-- The size Blizzard's target frame gives another player's buff (Blizzard_UnitFrame/Shared/TargetFrameAuraShared.lua),
-- so the line's icons read as the same buffs.
local ICON_SIZE = TargetFrameAuraContainerDefaults.SmallAuraSize
local OFFSET_X, OFFSET_Y = 24, 4 -- below PlayerFrame, clear of the party frames that follow it
local GAP = 4
-- How long the incoming buff's icon shows; a guess (docs/design.md, "The line under the portrait").
local INCOMING_SECONDS = 30
ns.INCOMING_SECONDS = INCOMING_SECONDS
local INCOMING_ALPHA = 0.6
-- Blizzard lays out the pet frame, class bars and totems under the portrait in this container
-- (Blizzard_UnitFrame/Mainline/PlayerFrame.xml); empty, it is this tall (PlayerFrameTemplates.xml, minimumHeight).
local CONTAINER = PlayerBottomManagedFrameContainer
local EMPTY_HEIGHT = 1

-- Blizzard's own choice for friendly player names (Options, Nameplates, Use Class Color for Names).
local CLASS_COLOR_CVAR = "nameplateUseClassColorForFriendlyPlayerUnitNames"

local frame

function ns.InitNeedFrame()
	-- A tap or click is a press of Buff Next, so the line is a secure button; the game hides it as a fight
	-- starts (a state driver), since addon code cannot show, hide or move it during one.
	frame = CreateFrame("Button", ns.BUTTON_NAME .. "Line", UIParent,
		"SecureActionButtonTemplate, SecureHandlerStateTemplate")
	frame:SetSize(160, ICON_SIZE)
	frame:Hide()
	-- Casts on release, once per tap, whatever Action Button Use Key Down says; the text is Buff Next's own. The
	-- template's click passes no mouse flag, so without useOnKeyDown false it waits for a down it never gets.
	frame:RegisterForClicks("AnyUp")
	frame:SetAttribute("useOnKeyDown", false)
	frame:SetAttribute("type", "click")
	frame:SetAttribute("clickbutton", _G[ns.BUTTON_NAME])
	frame:SetAttribute("_onstate-combat", [[ if newstate == "on" then self:Hide() end ]])
	RegisterStateDriver(frame, "combat", "[combat] on; off")
	frame.incoming = frame:CreateTexture(nil, "ARTWORK")
	frame.incoming:SetSize(ICON_SIZE, ICON_SIZE)
	frame.incoming:SetPoint("LEFT")
	frame.incoming:SetDesaturated(true)
	frame.incoming:SetAlpha(INCOMING_ALPHA)
	frame.icon = frame:CreateTexture(nil, "ARTWORK")
	frame.icon:SetSize(ICON_SIZE, ICON_SIZE)
	frame.name = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	frame.name:SetPoint("LEFT", frame.icon, "RIGHT", GAP, 0)
	-- One line within the frame, so a long name never runs over the frames beside it.
	frame.name:SetPoint("RIGHT", frame, "RIGHT")
	frame.name:SetJustifyH("LEFT")
	frame.name:SetWordWrap(false)
end

-- The icon goes, and the player who buffed you stops coming first, with nothing else changing around you, so a
-- refresh is asked for at each.
function ns.IncomingLanded()
	C_Timer.After(INCOMING_SECONDS, ns.RequestRefresh)
	C_Timer.After(ns.BUFFED_BY_SECONDS + 1, ns.RequestRefresh)
end

-- What the line shows, kept so a refresh with the same answer leaves it as it is.
local shown = {}

function ns.ShowNeed(need)
	if InCombatLockdown() then
		return
	end
	if not (need and ns.db.showNeed) then
		frame:Hide()
		return
	end
	local incoming = need.buffedWith and GetTime() - need.buffedAt < INCOMING_SECONDS
		and C_Spell.GetSpellTexture(need.buffedWith) or nil
	-- The icon itself, not only the spell, since a texture may arrive after the spell's first read.
	local icon = C_Spell.GetSpellTexture(need.spellID)
	local color = GetCVarBool(CLASS_COLOR_CVAR) and need.class and RAID_CLASS_COLORS[need.class] or nil
	-- Below whatever Blizzard shows under the portrait, read again each time, since a pet or form comes and goes.
	local under = CONTAINER and CONTAINER:IsShown() and CONTAINER:GetHeight() > EMPTY_HEIGHT or false
	if frame:IsShown() and shown.icon == icon and shown.name == need.name and shown.incoming == incoming
		and shown.color == color and shown.under == under then
		return
	end
	shown.icon, shown.name, shown.incoming, shown.color, shown.under = icon, need.name, incoming, color, under
	frame.incoming:SetShown(incoming ~= nil)
	frame.incoming:SetTexture(incoming)
	frame.icon:ClearAllPoints()
	if incoming then
		frame.icon:SetPoint("LEFT", frame.incoming, "RIGHT", GAP, 0)
	else
		frame.icon:SetPoint("LEFT")
	end
	frame.icon:SetTexture(icon)
	frame.name:SetText(color and color:WrapTextInColorCode(need.name) or need.name)
	frame:ClearAllPoints()
	if under then
		frame:SetPoint("TOPLEFT", CONTAINER, "BOTTOMLEFT", 0, -GAP)
	else
		frame:SetPoint("TOPLEFT", PlayerFrame, "BOTTOMLEFT", OFFSET_X, OFFSET_Y)
	end
	frame:Show()
end
