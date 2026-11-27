-- A one-line frame under your portrait, shown only while someone needs a buff of yours: your buff's icon and
-- the player's name in their class color. When that player just buffed you, their buff's icon shows first,
-- greyed, for a short while, which says why they come first. Out of combat only; it hides in a fight.
local _, ns = ...

local ICON_SIZE = 24
local OFFSET_X, OFFSET_Y = 24, 4 -- below PlayerFrame, clear of the party frames that follow it
local GAP = 4
-- How long the incoming buff's icon shows; a guess to check in game (docs/client-notes.md).
local INCOMING_SECONDS = 30
local INCOMING_ALPHA = 0.6
-- Blizzard lays out the pet frame, class bars and totems under the portrait in this container
-- (Blizzard_UnitFrame/Mainline/PlayerFrame.xml); empty, it is this tall (PlayerFrameTemplates.xml, minimumHeight).
local CONTAINER = PlayerBottomManagedFrameContainer
local EMPTY_HEIGHT = 1

local frame

function ns.InitNeedFrame()
	frame = CreateFrame("Frame", nil, UIParent)
	frame:SetSize(160, ICON_SIZE)
	frame:Hide()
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

-- The icon goes when its time is up, with nothing else changing around you, so a refresh is asked for then.
function ns.IncomingLanded()
	C_Timer.After(INCOMING_SECONDS, ns.RequestRefresh)
end

function ns.ShowNeed(need)
	if not (need and ns.db.showNeed) then
		frame:Hide()
		return
	end
	local incoming = need.buffedWith and GetTime() - need.buffedAt < INCOMING_SECONDS
	frame.incoming:SetShown(incoming)
	frame.incoming:SetTexture(incoming and C_Spell.GetSpellTexture(need.buffedWith) or nil)
	frame.icon:ClearAllPoints()
	if incoming then
		frame.icon:SetPoint("LEFT", frame.incoming, "RIGHT", GAP, 0)
	else
		frame.icon:SetPoint("LEFT")
	end
	frame.icon:SetTexture(C_Spell.GetSpellTexture(need.spellID))
	local class = select(2, UnitClass(need.unit))
	local color = ns.toolkit.Readable(class) and RAID_CLASS_COLORS[class]
	frame.name:SetText(color and color:WrapTextInColorCode(need.name) or need.name)
	-- Below whatever Blizzard shows under the portrait, read again each time, since a pet or form comes and goes.
	frame:ClearAllPoints()
	if CONTAINER and CONTAINER:IsShown() and CONTAINER:GetHeight() > EMPTY_HEIGHT then
		frame:SetPoint("TOPLEFT", CONTAINER, "BOTTOMLEFT", 0, -GAP)
	else
		frame:SetPoint("TOPLEFT", PlayerFrame, "BOTTOMLEFT", OFFSET_X, OFFSET_Y)
	end
	frame:Show()
end
