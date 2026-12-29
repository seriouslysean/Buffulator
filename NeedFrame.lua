-- A one-line frame under your portrait, shown only while someone needs a buff of yours: your buff's icon, the
-- player's name in their class color, then how many others wait. When that player buffed you, a small return arrow
-- sits on the icon's corner. Out of combat only; it hides in a fight.
local _, ns = ...

-- The size Blizzard's target frame gives another player's buff (Blizzard_UnitFrame/Shared/TargetFrameAuraShared.lua),
-- so the line's icons read as the same buffs.
local ICON_SIZE = TargetFrameAuraContainerDefaults.SmallAuraSize
local OFFSET_X, OFFSET_Y = 24, 4 -- below PlayerFrame, clear of the party frames that follow it
local GAP = 4
local WIDTH = 184
-- The arrow Blizzard lays over a merchant's buyback item (Blizzard_UIPanels_Game/Mainline/MerchantFrame.xml, UndoFrame).
local BACK_ATLAS = "common-icon-undo"
local BACK_SIZE, BACK_OVERHANG = 12, 3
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
	frame:SetSize(WIDTH, ICON_SIZE)
	frame:Hide()
	-- Casts on release, once per tap, whatever Action Button Use Key Down says; the text is Buff Next's own. The
	-- template's click passes no mouse flag, so without useOnKeyDown false it waits for a down it never gets.
	frame:RegisterForClicks("AnyUp")
	frame:SetAttribute("useOnKeyDown", false)
	frame:SetAttribute("type", "click")
	frame:SetAttribute("clickbutton", _G[ns.BUTTON_NAME])
	frame:SetAttribute("_onstate-combat", [[ if newstate == "on" then self:Hide() end ]])
	RegisterStateDriver(frame, "combat", "[combat] on; off")
	frame.icon = frame:CreateTexture(nil, "ARTWORK")
	frame.icon:SetSize(ICON_SIZE, ICON_SIZE)
	frame.icon:SetPoint("LEFT")
	frame.back = frame:CreateTexture(nil, "OVERLAY")
	frame.back:SetAtlas(BACK_ATLAS)
	frame.back:SetSize(BACK_SIZE, BACK_SIZE)
	frame.back:SetPoint("BOTTOMRIGHT", frame.icon, "BOTTOMRIGHT", BACK_OVERHANG, -BACK_OVERHANG)
	frame.name = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	frame.name:SetPoint("LEFT", frame.icon, "RIGHT", GAP, 0)
	frame.name:SetJustifyH("LEFT")
	frame.name:SetWordWrap(false)
	frame.time = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	frame.time:SetPoint("LEFT", frame.name, "RIGHT", GAP, 0)
	frame.time:SetJustifyH("LEFT")
	frame.time:SetWordWrap(false)
	frame.count = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	frame.count:SetPoint("LEFT", frame.time, "RIGHT", GAP, 0)
end

-- Time left, in the game's own abbreviation, with the space taken out: "30m", then "45s". The game rounds up, so
-- a buff at half an hour still reads 30m a second later.
function ns.LeftText(expires)
	local left = math.ceil(expires - GetTime())
	if left <= 0 then
		return ""
	end
	local abbr, value = SecondsToTimeAbbrev(left)
	return (abbr:format(value)):gsub(" ", "")
end

-- The corner time counts down on its own, from the end the scan last read, without a scan. It stops when the line
-- hides, a fight starts, or the end passes.
local timeTicker, timeExpires
local function StopTime()
	if timeTicker then
		timeTicker:Cancel()
		timeTicker = nil
	end
	timeExpires = nil
end
local function StartTime(expires)
	StopTime()
	timeExpires = expires
	local shown = ns.LeftText(expires)
	timeTicker = C_Timer.NewTicker(1, function()
		if InCombatLockdown() or not frame:IsShown() or not timeExpires or GetTime() >= timeExpires then
			StopTime()
			return
		end
		local text = ns.LeftText(timeExpires)
		if text ~= shown then
			shown = text
			frame.time:SetText(text)
		end
	end)
end

-- A player who buffed you stops being offered off screen, then stops coming first, with nothing else changing around
-- you, so a refresh is asked for at each. Both count from when the buff landed, which a fight can hide for a while.
function ns.IncomingLanded(at)
	local since = GetTime() - at
	-- Their buff is often none of ours, so its aura update starts no scan.
	ns.RequestRefresh()
	C_Timer.After(math.max(ns.OFF_SCREEN_SECONDS - since, 0), ns.RequestRefresh)
	C_Timer.After(math.max(ns.BUFFED_BY_SECONDS + 1 - since, 0), ns.RequestRefresh)
end

-- What the line shows, kept so a refresh with the same answer leaves it as it is.
local shown = {}

function ns.ShowNeed(need)
	if InCombatLockdown() then
		return
	end
	if not (need and ns.options.showNeed) then
		StopTime()
		frame.time:SetText("")
		frame:Hide()
		return
	end
	local back, others = need.buffedYou == true, need.others or 0
	-- The time shows whenever the player offered still wears the buff; a missing buff has none.
	local timeAt = need.expires
	-- The icon itself, not only the spell, since a texture may arrive after the spell's first read.
	local icon = C_Spell.GetSpellTexture(need.spellID)
	local color = GetCVarBool(CLASS_COLOR_CVAR) and need.class and RAID_CLASS_COLORS[need.class] or nil
	-- Below whatever Blizzard shows under the portrait, read again each time, since a pet or form comes and goes.
	local under = CONTAINER and CONTAINER:IsShown() and CONTAINER:GetHeight() > EMPTY_HEIGHT or false
	local same = frame:IsShown() and shown.icon == icon and shown.name == need.name and shown.back == back
		and shown.color == color and shown.under == under and shown.timeAt == timeAt
	if same and shown.others == others then
		return
	end
	shown.icon, shown.name, shown.back, shown.others, shown.color, shown.under, shown.timeAt =
		icon, need.name, back, others, color, under, timeAt
	-- In a crowd the count changes far more often than the player.
	if not same then
		frame.back:SetShown(back)
		frame.icon:SetTexture(icon)
		frame.name:SetText(color and color:WrapTextInColorCode(need.name) or need.name)
		frame.time:SetText(timeAt and ns.LeftText(timeAt) or "")
		if timeAt then
			StartTime(timeAt)
		else
			StopTime()
		end
	end
	frame.count:SetText(others > 0 and ("+%d"):format(others) or "")
	-- With no time shown the count goes straight after the name, as before the time was added.
	if timeAt then
		frame.count:SetPoint("LEFT", frame.time, "RIGHT", GAP, 0)
	else
		frame.count:SetPoint("LEFT", frame.name, "RIGHT", GAP, 0)
	end
	-- One line within the frame, so a long name is cut short before its count or the frames beside it.
	local room = WIDTH - ICON_SIZE - (timeAt and 3 or 2) * GAP - frame.count:GetUnboundedStringWidth()
		- frame.time:GetUnboundedStringWidth()
	frame.name:SetWidth(math.min(math.ceil(frame.name:GetUnboundedStringWidth()), room))
	if same then
		return
	end
	frame:ClearAllPoints()
	if under then
		frame:SetPoint("TOPLEFT", CONTAINER, "BOTTOMLEFT", 0, -GAP)
	else
		frame:SetPoint("TOPLEFT", PlayerFrame, "BOTTOMLEFT", OFFSET_X, OFFSET_Y)
	end
	frame:Show()
end
