-- Fixture: a slash command with a runtime error (nil db). The smoke test must fail.
local db
SLASH_BROKEN1 = "/broken"
SlashCmdList.BROKEN = function(msg) print(db.count .. msg) end
