--[[
	KebabSounds  (ModuleScript)
	Ort: ReplicatedStorage > KebabSounds

	Alle Soundeffekte des Spiels an EINER Stelle. Hier sind bewusst KEINE
	Sound-IDs eingetragen (es werden keine IDs erfunden). Ohne ID bleibt der
	jeweilige Effekt stumm – alles andere funktioniert normal.

	So traegst du eigene Sounds ein:
	  1. Roblox Studio > Fenster "Toolbox" > Creator Store > Kategorie "Audio"
	  2. nach einem passenden Geraeusch suchen (z. B. "coin", "build", "pop",
	     "fanfare", "whoosh"). Laut Roblox-Dokumentation enthaelt der Creator
	     Store frei nutzbare Soundeffekte (viele von Roblox selbst). Nimm nur
	     Audio, das du verwenden darfst.
	  3. Rechtsklick auf den Sound > "Copy Asset ID"
	  4. hier eintragen, z. B.  coin = "rbxassetid://<kopierte Zahl>",

	Sounds werden nur auf dem Geraet des Spielers abgespielt (Client) und
	respektieren die Einstellung "Soundeffekte" (Attribut KS_Sounds).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Sounds = {}

Sounds.Ids = {
	click = "", -- Menue-Knopf
	padStep = "", -- Kauf-Pad betreten
	build = "", -- Bau beginnt (Hammer / Whoosh)
	buildDone = "", -- Bau fertig (heller Ping)
	purchase = "", -- Kauf bestaetigt (Kasse)
	denied = "", -- Kauf abgelehnt (dumpfer Ton)
	coin = "", -- Geld erhalten
	stageUp = "", -- neue Unternehmensstufe (Fanfare)
	questDone = "", -- Aufgabe erledigt
	reward = "", -- Belohnung abgeholt
	levelUp = "", -- neues Level
	teleport = "", -- Teleport
	equip = "", -- Pet ausgeruestet
	unequip = "", -- Pet abgelegt
	hatchShake = "", -- Ei zittert
	hatchCrack = "", -- Ei bricht auf
	hatchReveal = "", -- normales Pet
	hatchEpic = "", -- episches Pet
	hatchLegendary = "", -- legendaeres Pet (unverwechselbar)
}

Sounds.Volume = {
	default = 0.5,
	stageUp = 0.7,
	hatchLegendary = 0.9,
	coin = 0.35,
	click = 0.3,
}

local lastPlayed: { [string]: number } = {}

-- Spielt einen Sound (nur auf dem Client). parent = BasePart fuer 3D-Ton,
-- speed = Abspielgeschwindigkeit/Tonhoehe (1 = normal).
function Sounds.play(key: string, parent: Instance?, speed: number?): Sound?
	if not RunService:IsClient() then
		return nil
	end
	local id = Sounds.Ids[key]
	if type(id) ~= "string" or id == "" then
		return nil
	end
	local player = Players.LocalPlayer
	if player and player:GetAttribute("KS_Sounds") == false then
		return nil
	end
	-- derselbe Sound hoechstens alle 0,06 s (kein Dauerrattern)
	if os.clock() - (lastPlayed[key] or 0) < 0.06 then
		return nil
	end
	lastPlayed[key] = os.clock()
	local sound = Instance.new("Sound")
	sound.Name = "KebabSound_" .. key
	sound.SoundId = id
	sound.Volume = Sounds.Volume[key] or Sounds.Volume.default
	sound.PlaybackSpeed = math.clamp(speed or 1, 0.5, 2)
	sound.Parent = if parent and parent:IsA("BasePart") then parent else SoundService
	sound:Play()
	sound.Ended:Connect(function()
		sound:Destroy()
	end)
	task.delay(12, function()
		if sound.Parent then
			sound:Destroy()
		end
	end)
	return sound
end

-- Gibt es fuer diesen Schluessel eine ID? (fuer die Anzeige in den Optionen)
function Sounds.configured(): number
	local count = 0
	for _, id in Sounds.Ids do
		if id ~= "" then
			count += 1
		end
	end
	return count
end

return Sounds
