-- Integrationen aus den angehaengten Dateien:
--   1) Pet-Modelle aus einem Pet-Paket ($40 Pet System) per Namensabgleich
--   2) Tagesbonus (Idee aus DailyReward1.0, sicher neu umgesetzt)
--   3) PBR-Texturen (Stylized_PBR_Textures) ueber MaterialService
local Sim = ...
local check, invoke = Sim.check, Sim.invoke
local alice = Sim.alice
local ws = Sim.Workspace
local SSS = Sim.getService("ServerScriptService")
local RS = Sim.getService("ReplicatedStorage")
local req = Sim.makeEnv(nil).require
local Data = req(SSS.KebabData)
local Daily = req(SSS.KebabDaily)
local Materials = req(SSS.KebabMaterials)
local PetModels = req(RS.KebabPetModels)
local Assets = req(RS.KebabAssets)
local Config = Sim.Config
local data = Data.get(alice)
local ui = alice.PlayerGui.KebabUI
local errorsBefore = #Sim.errors
local V3, CF, Enum = Sim.Vector3, Sim.CFrame, Sim.Enum
local new = Sim.Instance.new

local function click(face)
	Sim.getSignal(face, "Activated"):Fire()
	Sim.advance(0.3)
end

-------------------------------------------------------------------------------
-- 1) Pet-Paket: Modelle mit anderem Namen/Schreibweise werden gefunden
-------------------------------------------------------------------------------
local overrides = new("Folder")
overrides.Name = "KebabAssetOverrides"
local petsFolder = new("Folder")
petsFolder.Name = "Pets" -- so heisst der Ordner im Pet-Paket
petsFolder.Parent = overrides
local function packPet(name, size)
	-- wie im Paket: ein Model mit einem Teil, PrimaryPart gesetzt
	local m = new("Model")
	m.Name = name
	local p = new("Part")
	p.Name = "Pet"
	p.Size = size
	p.CFrame = CF.new(50, 20, 50)
	p.Anchored = false
	p.CanCollide = true
	p.Parent = m
	m.PrimaryPart = p
	local flying = new("BoolValue")
	flying.Name = "Flying"
	flying.Parent = p
	local bad = new("Script") -- darf nie mitkommen
	bad.Name = "Virus"
	bad.Parent = p
	m.Parent = petsFolder
	return m
end
packPet("Dog", V3.new(1.2, 1.4, 1.6))
packPet("Squid", V3.new(1.5, 2, 1.5))
packPet("Chicken", V3.new(1, 1, 1)) -- gibt es bei uns nicht: wird ignoriert
overrides.Parent = RS

check(Assets.find("Pets", "dog") ~= nil, "pack pet found case-insensitively (Dog -> dog)")
check(Assets.find("Pets", "octopus") ~= nil and Assets.find("Pets", "octopus").Name == "Squid", "alias: octopus uses the pack's Squid")
check(Assets.find("Pets", "hedgehog") == nil, "pets missing from the pack stay built-in")
local dog = PetModels.build("dog")
check(dog ~= nil and dog:GetAttribute("Override") == true, "dog model built from the pack mesh")
if dog then
	local scripts, loose, collide = 0, 0, 0
	for _, d in dog:GetDescendants() do
		if d.ClassName == "Script" or d.ClassName == "LocalScript" or d.ClassName == "ModuleScript" then
			scripts += 1
		elseif Sim.isA(d.ClassName, "BasePart") then
			if not d.Anchored then
				loose += 1
			end
			if d.CanCollide then
				collide += 1
			end
		end
	end
	check(scripts == 0, "scripts from the pack model are removed")
	check(loose == 0 and collide == 0, "pack pet parts anchored and without collision")
	local height = dog:GetAttribute("Height")
	check(type(height) == "number" and math.abs(height - 3.2) < 0.05, "pack pet scaled to pet height (" .. tostring(height) .. ")")
	check(dog:GetPivot().Position.Magnitude < 0.01, "pack pet pivot moved to origin")
	check(dog:GetAttribute("Rarity") == "Common", "pack pet keeps our rarity data")
	dog:Destroy()
end
local octo = PetModels.build("octopus")
check(octo ~= nil and octo:GetAttribute("Override") == true, "octopus model built from Squid")
if octo then
	octo:Destroy()
end
local hedgehog = PetModels.build("hedgehog")
check(hedgehog ~= nil and hedgehog:GetAttribute("Override") ~= true, "hedgehog keeps the built-in model")
if hedgehog then
	hedgehog:Destroy()
end
overrides:Destroy()
local dogAgain = PetModels.build("dog")
check(dogAgain ~= nil and dogAgain:GetAttribute("Override") ~= true, "without the pack the built-in dog is used again")
if dogAgain then
	dogAgain:Destroy()
end

-------------------------------------------------------------------------------
-- 2) Tagesbonus
-------------------------------------------------------------------------------
check(Config.dailyReward(1, 0) == 150, "day 1 minimum reward")
local r7 = Config.dailyReward(7, 1000)
check(r7 == 900000, "day 7 scales with income (" .. r7 .. ")")
check(Config.dailyReward(3, 0 / 0) == 400, "NaN income falls back to minimum")
local clean = Data.sanitize({ Daily = { LastDay = 20000.7, Streak = 99 } })
check(clean.Daily.LastDay == 20000 and clean.Daily.Streak == #Config.DailyRewards, "daily data sanitized")
check(Data.sanitize({ Daily = "kaputt" }).Daily.LastDay == -1, "broken daily data -> defaults")

local realNow = Daily.now
local T = 1800000000 -- fester Testzeitpunkt (Tag 20833)
Daily.now = function()
	return T
end
data.Daily.LastDay = -1
data.Daily.Streak = 0
Sim.advance(0.5)

-- Abzeichen und Fenster im Client
local bonusFace = ui.MenuLeft:FindFirstChild("Bonus") and ui.MenuLeft.Bonus:FindFirstChild("Face")
check(bonusFace ~= nil, "bonus button in the left menu")
local Economy = req(SSS.KebabEconomy)
Economy.pushState(alice)
Sim.advance(2.5)
local badgeVisible = false
for _, d in (bonusFace and bonusFace:GetChildren() or {}) do
	if d.ClassName == "Frame" and d.Visible and d.Size.X.Offset == 28 then
		badgeVisible = true
	end
end
check(badgeVisible, "bonus badge shows that a reward is waiting")
if bonusFace then
	click(bonusFace)
end
local panel = ui:FindFirstChild("DailyPanel")
check(panel ~= nil and panel.Visible, "daily panel opens from the menu")
local days = panel and panel:FindFirstChild("Days", true)
local dayCount = 0
for _, c in (days and days:GetChildren() or {}) do
	if string.sub(c.Name, 1, 3) == "Day" then
		dayCount += 1
	end
end
check(dayCount == 7, "seven day cards shown (" .. dayCount .. ")")
local claimHolder = panel and panel:FindFirstChild("Claim", true)
check(claimHolder ~= nil and claimHolder.Visible and claimHolder:GetAttribute("Enabled") == true, "claim button active when the bonus is ready")
local xp0 = data.XP
local expected = Config.dailyReward(1, Economy.getStats(alice).estimatedIncome)
if claimHolder then
	click(claimHolder.Face)
end
local snap = Daily.snapshot(alice)
check(data.Daily.Streak == 1 and data.Daily.LastDay == math.floor(T / 86400), "day 1 claimed via the window")
local notes = 0
for i = 1, #Sim.remoteLog do
	local e = Sim.remoteLog[i]
	local payload = e.args[1]
	if e.remote == "Notify" and e.player == alice and type(payload) == "table" and string.find(payload.text, "Tagesbonus (Tag 1)", 1, true)
		and string.find(payload.text, Config.formatMoney(expected), 1, true) then
		notes += 1
	end
end
check(notes == 1, "day 1 reward " .. Config.formatMoney(expected) .. " credited and announced once (" .. notes .. ")")
check(data.XP - xp0 >= Config.DailyRewards[1].xp, "XP for day 1 credited")
check(snap.available == false, "bonus not available again the same day")
Sim.advance(1)
local status = panel and panel:FindFirstChild("Status", true)
check(status ~= nil and string.find(status.Text, "abgeholt") ~= nil, "window shows claimed + countdown: " .. tostring(status and status.Text))
claimHolder = panel and panel:FindFirstChild("Claim", true)
check(claimHolder == nil or claimHolder.Visible == false, "claim button hidden after claiming")

-- zweimal am selben Tag / Spam: nichts mehr
local second = invoke("DailyClaim")
local third = invoke("DailyClaim")
check(not second.ok and not third.ok, "second claim on the same day refused")
-- direkt aufgerufen (ohne Zeitfortschritt, also ohne passives Einkommen dazwischen)
local m1 = data.Money
check(not (Daily.claim(alice)), "direct second claim refused")
check(data.Money == m1, "no money from refused claims")

-- naechster Tag: Tag 2
T += 86400
local money2 = data.Money
local expected2 = Config.dailyReward(2, Economy.getStats(alice).estimatedIncome) -- vor dem Abholen (XP kann das Level erhoehen)
local okDirect, _, reward2 = Daily.claim(alice)
check(okDirect and reward2.day == 2 and data.Daily.Streak == 2, "next day continues the streak (day 2)")
check(okDirect and data.Money - money2 == reward2.money and reward2.money == expected2, string.format("exact day 2 money credited (%.0f / %.0f)", reward2 and reward2.money or -1, expected2))
-- gleicher Tag, zwei schnelle Anfragen: genau eine Belohnung
T += 86400
local a = invoke("DailyClaim")
local b = invoke("DailyClaim")
check((a.ok and 1 or 0) + (b.ok and 1 or 0) == 1, "two quick requests -> exactly one reward")
check(data.Daily.Streak == 3, "streak day 3")
-- Luecke: zurueck auf Tag 1
T += 3 * 86400
local gap = invoke("DailyClaim")
check(gap.ok and gap.reward.day == 1, "missed days reset the streak to day 1")
-- nach Tag 7 beginnt die Reihe von vorn
data.Daily.Streak = 7
data.Daily.LastDay = math.floor(T / 86400)
T += 86400
local wrap = invoke("DailyClaim")
check(wrap.ok and wrap.reward.day == 1, "after day 7 the streak starts again")
-- Uhr laeuft rueckwaerts (Serverzeit): keine Belohnung
T -= 2 * 86400
check(not invoke("DailyClaim").ok, "clock going backwards gives no reward")
Daily.now = realNow
-- Fenster schliessen
local closeFace = panel and panel.Header:FindFirstChild("Button", true)
if closeFace then
	closeFace = closeFace:FindFirstChild("Face") or closeFace
	click(closeFace)
end

-------------------------------------------------------------------------------
-- 3) PBR-Texturen ueber MaterialService
-------------------------------------------------------------------------------
local MaterialService = Sim.getService("MaterialService")
check(Materials.apply() == 0, "without texture pack nothing changes")
local textures = new("Folder")
textures.Name = "Textures"
local function variant(name, base, parent)
	local v = new("MaterialVariant")
	v.Name = name
	v.BaseMaterial = base
	v.Parent = parent or textures
	return v
end
local sub = new("Folder")
sub.Name = "Folder"
sub.Parent = textures
variant("Grass_", Enum.Material.Grass)
variant("Rock", Enum.Material.Rock, sub)
variant("Ground", Enum.Material.Plastic, sub) -- falsches Basis-Material: nicht verwenden
variant("Bark", Enum.Material.Wood)
textures.Parent = MaterialService
local applied = Materials.apply()
check(applied >= 3, "texture pack applied (" .. applied .. ")")
check(Sim.materialOverrides.Grass == "Grass_", "grass uses the pack's grass")
check(Sim.materialOverrides.Rock == "Rock", "rock uses the pack's rock (from a sub folder)")
check(Sim.materialOverrides.Ground == nil, "variant with wrong base material ignored")
check(MaterialService:FindFirstChild("Rock") ~= nil, "used variant moved directly under MaterialService")
local trunks, barked = 0, 0
for _, d in ws.KebabWorld:GetDescendants() do
	if d.Name == "Trunk" and Sim.isA(d.ClassName, "BasePart") then
		trunks += 1
		if d.MaterialVariant == "Bark" then
			barked += 1
		end
	end
end
check(trunks > 0 and barked == trunks, "tree trunks get the bark texture (" .. barked .. "/" .. trunks .. ")")
MaterialService:SetAttribute("KebabPBR", false)
check(Materials.apply() == 0, "KebabPBR=false switches the textures off")
MaterialService:SetAttribute("KebabPBR", nil)
textures:Destroy()

check(#Sim.errors == errorsBefore, "no errors in attachment integration tests")
for i = errorsBefore + 1, #Sim.errors do
	print("  attachments error: " .. tostring(Sim.errors[i]))
end
