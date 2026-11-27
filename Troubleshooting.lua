local _, ns = ...

--@debug@
-- A checkout turns on the toolkit's working-build helpers and keeps a log of what the addon did: each
-- buff that landed on you and each macro rewrite (ns.Trace). Stripped from releases.
function ns.StartWorkingLog()
	ns.toolkit:EnableWorkingBuild()
	ns.toolkit:StartLog(ns.module, ns.db, {})
end

-- Test of an open question (docs/client-notes.md): whether custom emote text may go out from a timer, with
-- no key press. Labeled as a test, since players nearby see it.
local TEST_EMOTE_DELAY = 3
table.insert(ns.commands, { action = "emotetest", troubleshooting = true,
	description = "Send a test custom emote in 3 seconds",
	run = function()
		C_Timer.After(TEST_EMOTE_DELAY, function()
			local ok, problem = pcall(SendChatMessage, "Test emote from Buffulator, please ignore.", "EMOTE")
			ns.Trace(("emote test: sent %s %s"):format(tostring(ok), tostring(problem)))
		end)
	end })
--@end-debug@
