local _, ns = ...

--@debug@
-- A checkout turns on the toolkit's working-build helpers and keeps a log of what the addon did: each
-- buff that landed on you and each macro rewrite (ns.Trace). Stripped from releases.
function ns.StartWorkingLog()
	ns.toolkit:EnableWorkingBuild()
	ns.toolkit:StartLog(ns.module, ns.db, {})
end
--@end-debug@
