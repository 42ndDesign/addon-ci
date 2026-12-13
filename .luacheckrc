-- Lints smoke/ (the fake client sets and reads WoW globals on purpose).
std = "lua51"
max_line_length = false
files["smoke/"] = { allow_defined_top = true, globals = { "_G", "AddonCI", "SlashCmdList", "UIParent" } }
files["smoke/wow.lua"] = { ignore = { "122", "212" } }
