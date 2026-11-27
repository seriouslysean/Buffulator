-- A small frame under your portrait, shown only while someone needs a buff of yours: the buff's icon, the
-- player's name in their class color. Out of combat only; it hides in a fight.
local _, ns = ...
local L = ns.L

local ICON_SIZE = 24
local OFFSET_X, OFFSET_Y = 24, 4 -- below PlayerFrame, clear of the party frames that follow it
local GAP = 4
-- Blizzard lays out the pet frame, class bars and totems under the portrait in this container
-- (Blizzard_UnitFrame/Mainline/PlayerFrame.xml); empty, it is this tall (PlayerFrameTemplates.xml, minimumHeight).
local CONTAINER = PlayerBottomManagedFrameContainer
local EMPTY_HEIGHT = 1

local frame

function ns.InitNeedFrame()
	frame = CreateFrame("Frame", nil, UIParent)
	frame:SetSize(160, ICON_SIZE)
	frame:Hide()
	frame.icon = frame:CreateTexture(nil, "ARTWORK")
	frame.icon:SetSize(ICON_SIZE, ICON_SIZE)
	frame.icon:SetPoint("LEFT")
	frame.name = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	frame.name:SetPoint("TOPLEFT", frame.icon, "TOPRIGHT", GAP, 0)
	-- One line within the frame, so a long name never runs over the frames beside it.
	frame.name:SetPoint("RIGHT", frame, "RIGHT")
	frame.name:SetJustifyH("LEFT")
	frame.name:SetWordWrap(false)
	frame.hint = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	frame.hint:SetPoint("BOTTOMLEFT", frame.icon, "BOTTOMRIGHT", GAP, 0)
	frame.hint:SetPoint("RIGHT", frame, "RIGHT")
	frame.hint:SetJustifyH("LEFT")
	frame.hint:SetWordWrap(false)
end

function ns.ShowNeed(need)
	if not (need and ns.db.showNeed) then
		frame:Hide()
		return
	end
	frame.icon:SetTexture(C_Spell.GetSpellTexture(need.spellID))
	local class = select(2, UnitClass(need.unit))
	local color = ns.toolkit.Readable(class) and RAID_CLASS_COLORS[class]
	frame.name:SetText(color and color:WrapTextInColorCode(need.name) or need.name)
	frame.hint:SetText(need.buffedYou and L["Buffed you"] or C_Spell.GetSpellName(need.spellID))
	-- Below whatever Blizzard shows under the portrait, read again each time, since a pet or form comes and goes.
	frame:ClearAllPoints()
	if CONTAINER and CONTAINER:IsShown() and CONTAINER:GetHeight() > EMPTY_HEIGHT then
		frame:SetPoint("TOPLEFT", CONTAINER, "BOTTOMLEFT", 0, -GAP)
	else
		frame:SetPoint("TOPLEFT", PlayerFrame, "BOTTOMLEFT", OFFSET_X, OFFSET_Y)
	end
	frame:Show()
end
