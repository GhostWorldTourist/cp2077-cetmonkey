-- Fallback list, used only if this CET build does not expose dir().
--
-- Keep it in sync with the files actually beside it. A name here that is not on
-- disk fails to load under the fallback; a file on disk that is missing here is
-- invisible under the fallback and works fine when dir() is available, which is
-- how a gap goes unnoticed for months.
--
-- Scripts delivered by OTHER mods are deliberately absent. This file ships with
-- CETMonkey and cannot promise a file it does not own; dir() finds those.
return {
	"arm-cyberware-compare.lua",
	"balance-snapshot.lua",
	"door-seal-toggle.lua",
	"identify-target.lua",
	"inventory-dump.lua",
	"item-price.lua",
	"log-target-position.lua",
	"status-effects.lua",
	"vendor-stock.lua",
}
