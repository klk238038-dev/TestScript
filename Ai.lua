-- ============================================================================
-- ФАЙЛ: AI_ResidenceMassacre_Full.lua
-- ОДИН ЦЕЛЬНЫЙ СКРИПТ НА LUAU (без обрывок, со встроенными профилями,
-- обучением Q-learning, сохранением в DataStoreService и авто-сборкой GUI)
-- Куда класть: ServerScriptService -> Script (с именем AI_ResidenceMassacre_Full)
-- ============================================================================

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

-- 1. Создаём RemoteEvent автоматически, если его ещё нет
local ControlEvent = ReplicatedStorage:FindFirstChild("AI_ControlEvent")
if not ControlEvent then
	ControlEvent = Instance.new("RemoteEvent")
	ControlEvent.Name = "AI_ControlEvent"
	ControlEvent.Parent = ReplicatedStorage
end

-- 2. Профили знаний (пока только Residence Massacre, легко добавить другие)
local Profiles = {
	ResidenceMassacre = {
		key = "ResidenceMassacre",
		name = "Residence Massacre",
		description = "Выживание в доме: укрытие, камеры, свет, взаимодействие.",
		datastoreName = "AI_Brain_ResidenceMassacre_v1",
		brainKey = "brain_weights_v1",
		actions = { "Wait", "Hide", "Cameras", "ToggleLight", "MoveForward", "Interact" },
		learningRate = 0.25,
		discount = 0.85,
		exploration = 0.35,
		minExploration = 0.05,
		explorationDecay = 0.995,
		stepDelay = 0.35,
		saveEveryEpisodes = 3,
	},
}

local function getSortedProfileList()
	local list = {}
	for key, prof in pairs(Profiles) do
		table.insert(list, {
			key = key,
			name = prof.name,
			description = prof.description,
		})
	end
	table.sort(list, function(a, b)
		return a.name < b.name
	end)
	return list
end

-- 3. Состояние агента и памяти
local activeProfileKey = "ResidenceMassacre"
local mode = "TRAIN" -- "TRAIN" | "PLAY"
local running = true

local profile = Profiles[activeProfileKey]
local store = DataStoreService:GetDataStore(profile.datastoreName)

local brain = {}
local stats = {
	episodes = 0,
	totalSteps = 0,
	bestSurvivalTime = 0,
}

local dataStoreAvailable = true

local function buildStatusPayload()
	return {
		type = "STATUS",
		activeProfileKey = activeProfileKey,
		profileName = profile.name,
		profiles = getSortedProfileList(),
		mode = mode,
		running = running,
		episodes = stats.episodes or 0,
		totalSteps = stats.totalSteps or 0,
		bestSurvivalTime = math.floor((stats.bestSurvivalTime or 0) * 10) / 10,
		dataStoreAvailable = dataStoreAvailable,
	}
end

local function broadcastStatus(targetPlayer)
	local payload = buildStatusPayload()
	if targetPlayer then
		pcall(function()
			ControlEvent:FireClient(targetPlayer, payload)
		end)
	else
		for _, plr in ipairs(Players:GetPlayers()) do
			pcall(function()
				ControlEvent:FireClient(plr, payload)
			end)
		end
	end
end

local function loadBrain()
	brain = {}
	stats = {
		episodes = 0,
		totalSteps = 0,
		bestSurvivalTime = 0,
	}

	local ok, data = pcall(function()
		return store:GetAsync(profile.brainKey)
	end)

	if ok then
		dataStoreAvailable = true
		if type(data) == "table" then
			brain = type(data.brain) == "table" and data.brain or {}
			if type(data.stats) == "table" then
				stats.episodes = tonumber(data.stats.episodes) or 0
				stats.totalSteps = tonumber(data.stats.totalSteps) or 0
				stats.bestSurvivalTime = tonumber(data.stats.bestSurvivalTime) or 0
			end
			print(string.format("[AI] Загружены знания [%s]: эпизодов=%d, шагов=%d, рекорд=%.1fs",
				profile.name, stats.episodes, stats.totalSteps, stats.bestSurvivalTime))
		else
			print(string.format("[AI] Новая база знаний [%s]", profile.name))
		end
	else
		dataStoreAvailable = false
		warn("[AI] DataStore недоступен при загрузке (включи Studio Access to API Services): " .. tostring(data))
	end

	broadcastStatus()
end

local function saveBrain()
	local payload = {
		brain = brain,
		stats = stats,
		updatedAt = os.time(),
	}

	local ok, err = pcall(function()
		store:SetAsync(profile.brainKey, payload)
	end)

	if ok then
		dataStoreAvailable = true
		print(string.format("[AI] Умения сохранены [%s] -> %s", profile.name, profile.datastoreName))
	else
		dataStoreAvailable = false
		warn("[AI] Ошибка сохранения [%s]: %s", profile.name, tostring(err))
	end

	broadcastStatus()
end

local function switchProfile(newKey)
	if not Profiles[newKey] then
		warn("[AI] Профиль не найден: " .. tostring(newKey))
		return
	end
	if mode == "TRAIN" then
		saveBrain()
	end
	activeProfileKey = newKey
	profile = Profiles[activeProfileKey]
	store = DataStoreService:GetDataStore(profile.datastoreName)
	loadBrain()
end

local function resetBrain()
	brain = {}
	stats = {
		episodes = 0,
		totalSteps = 0,
		bestSurvivalTime = 0,
	}
	saveBrain()
	print(string.format("[AI] Память профиля [%s] очищена", profile.name))
end

-- 4. Функции Q-learning
local function readGameContext(player)
	return {
		dangerLevel = tonumber(workspace:GetAttribute("DangerLevel")) or 0,
		batteryBucket = tonumber(player:GetAttribute("BatteryBucket")) or 2,
		inSafe = player:GetAttribute("InSafeZone") == true,
	}
end

local function getStateKey(ctx)
	local d = math.clamp(math.floor(ctx.dangerLevel or 0), 0, 3)
	local b = math.clamp(math.floor(ctx.batteryBucket or 2), 0, 3)
	local s = ctx.inSafe and 1 or 0
	return string.format("d%d_b%d_s%d", d, b, s)
end

local function ensureState(stateKey)
	if not brain[stateKey] then
		brain[stateKey] = {}
		for _, act in ipairs(profile.actions) do
			brain[stateKey][act] = 0
		end
	end
end

local function chooseAction(stateKey)
	ensureState(stateKey)
	local eps = (mode == "PLAY") and 0 or profile.exploration

	if math.random() < eps then
		return profile.actions[math.random(1, #profile.actions)]
	end

	local bestAction = profile.actions[1]
	local bestScore = -math.huge
	for _, act in ipairs(profile.actions) do
		local score = tonumber(brain[stateKey][act]) or 0
		if score > bestScore then
			bestScore = score
			bestAction = act
		end
	end
	return bestAction
end

local function learnStep(stateKey, action, reward, nextStateKey)
	if mode ~= "TRAIN" then
		return
	end
	ensureState(stateKey)
	ensureState(nextStateKey)

	local maxNext = -math.huge
	for _, act in ipairs(profile.actions) do
		local v = tonumber(brain[nextStateKey][act]) or 0
		if v > maxNext then
			maxNext = v
		end
	end

	local oldQ = tonumber(brain[stateKey][action]) or 0
	local target = reward + profile.discount * maxNext
	brain[stateKey][action] = oldQ + profile.learningRate * (target - oldQ)

	profile.exploration = math.max(
		profile.minExploration,
		profile.exploration * profile.explorationDecay
	)
end

local function executeAction(player, character, action)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root then
		return
	end

	if action == "MoveForward" then
		humanoid:Move(root.CFrame.LookVector, false)
	elseif action == "Wait" then
		humanoid:Move(Vector3.zero, false)
	elseif action == "Hide" then
		player:SetAttribute("AI_LastAction", "Hide")
	elseif action == "Cameras" then
		player:SetAttribute("AI_LastAction", "Cameras")
	elseif action == "ToggleLight" then
		local lightOn = player:GetAttribute("FlashlightOn") == true
		player:SetAttribute("FlashlightOn", not lightOn)
	elseif action == "Interact" then
		player:SetAttribute("AI_LastAction", "Interact")
	end
end

-- 5. Клиентское меню (выдаётся каждому игроку автоматически)
local CLIENT_GUI_SOURCE = [[
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ControlEvent = ReplicatedStorage:WaitForChild("AI_ControlEvent")
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local existing = playerGui:FindFirstChild("AI_ControlMenu")
if existing then existing:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "AI_ControlMenu"
gui.ResetOnSpawn = false
gui.Parent = playerGui

local frame = Instance.new("Frame")
frame.Size = UDim2.new(0, 270, 0, 300)
frame.Position = UDim2.new(0, 16, 0, 16)
frame.BackgroundColor3 = Color3.fromRGB(24, 24, 28)
frame.BorderSizePixel = 0
frame.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = frame

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 6)
layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
layout.Parent = frame

local pad = Instance.new("UIPadding")
pad.PaddingTop = UDim.new(0, 10)
pad.PaddingLeft = UDim.new(0, 10)
pad.PaddingRight = UDim.new(0, 10)
pad.Parent = frame

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 24)
title.BackgroundTransparency = 1
title.TextColor3 = Color3.fromRGB(255, 255, 255)
title.Font = Enum.Font.GothamBold
title.TextSize = 15
title.Text = "ИИ-Агент (База знаний)"
title.Parent = frame

local statusText = Instance.new("TextLabel")
statusText.Size = UDim2.new(1, 0, 0, 56)
statusText.BackgroundTransparency = 1
statusText.TextColor3 = Color3.fromRGB(205, 215, 225)
statusText.Font = Enum.Font.Gotham
statusText.TextSize = 12
statusText.TextWrapped = true
statusText.TextXAlignment = Enum.TextXAlignment.Left
statusText.Text = "Подключение..."
statusText.Parent = frame

local function makeBtn(label, bg)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, 0, 0, 32)
	b.BackgroundColor3 = bg
	b.TextColor3 = Color3.fromRGB(255, 255, 255)
	b.Font = Enum.Font.GothamMedium
	b.TextSize = 13
	b.Text = label
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 6)
	c.Parent = b
	b.Parent = frame
	return b
end

local profiles = {}
local profileIdx = 1
local currentMode = "TRAIN"
local isRunning = true

local profileBtn = makeBtn("Профиль: Residence Massacre", Color3.fromRGB(60, 80, 120))
local modeBtn = makeBtn("Режим: TRAIN", Color3.fromRGB(46, 125, 50))
local runBtn = makeBtn("Статус: РАБОТАЕТ", Color3.fromRGB(110, 90, 40))
local saveBtn = makeBtn("Сохранить знания", Color3.fromRGB(40, 100, 140))
local resetBtn = makeBtn("Сбросить память", Color3.fromRGB(140, 50, 50))

profileBtn.MouseButton1Click:Connect(function()
	if #profiles == 0 then return end
	profileIdx = (profileIdx % #profiles) + 1
	ControlEvent:FireServer("SET_PROFILE", profiles[profileIdx].key)
end)

modeBtn.MouseButton1Click:Connect(function()
	currentMode = (currentMode == "TRAIN") and "PLAY" or "TRAIN"
	ControlEvent:FireServer("SET_MODE", currentMode)
end)

runBtn.MouseButton1Click:Connect(function()
	isRunning = not isRunning
	ControlEvent:FireServer("SET_RUNNING", isRunning)
end)

saveBtn.MouseButton1Click:Connect(function()
	ControlEvent:FireServer("SAVE")
end)

resetBtn.MouseButton1Click:Connect(function()
	ControlEvent:FireServer("RESET")
end)

ControlEvent.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" or payload.type ~= "STATUS" then return end
	profiles = payload.profiles or {}
	currentMode = payload.mode or "TRAIN"
	isRunning = payload.running ~= false

	for i, item in ipairs(profiles) do
		if item.key == payload.activeProfileKey then
			profileIdx = i
			break
		end
	end

	profileBtn.Text = "Профиль: " .. tostring(payload.profileName or "Residence Massacre")
	modeBtn.Text = (currentMode == "TRAIN") and "Режим: TRAIN (обучение)" or "Режим: PLAY (по знаниям)"
	modeBtn.BackgroundColor3 = (currentMode == "TRAIN") and Color3.fromRGB(46, 125, 50) or Color3.fromRGB(30, 100, 160)
	runBtn.Text = isRunning and "Статус: РАБОТАЕТ (пауза)" or "Статус: ПАУЗА (старт)"

	local dsLabel = payload.dataStoreAvailable and "OK" or "OFFLINE"
	statusText.Text = string.format(
		"Эпизодов: %d | Шагов: %d\nРекорд: %.1f сек. | DS: %s",
		payload.episodes or 0,
		payload.totalSteps or 0,
		payload.bestSurvivalTime or 0,
		dsLabel
	)
end)

ControlEvent:FireServer("GET_STATUS")
]]

local function attachMenuToPlayer(player)
	local playerGui = player:WaitForChild("PlayerGui", 15)
	if not playerGui then return end
	local existing = playerGui:FindFirstChild("AI_Menu_Runtime")
	if existing then existing:Destroy() end

	local ls = Instance.new("LocalScript")
	ls.Name = "AI_Menu_Runtime"
	ls.Source = CLIENT_GUI_SOURCE
	ls.Parent = playerGui
end

Players.PlayerAdded:Connect(function(player)
	task.spawn(function()
		attachMenuToPlayer(player)
		task.wait(0.5)
		broadcastStatus(player)
	end)
end)

for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(function()
		attachMenuToPlayer(player)
		broadcastStatus(player)
	end)
end

-- 6. Команды от клиента
ControlEvent.OnServerEvent:Connect(function(player, command, value)
	if command == "GET_STATUS" then
		broadcastStatus(player)
	elseif command == "SET_PROFILE" then
		switchProfile(tostring(value))
	elseif command == "SET_MODE" then
		if value == "TRAIN" or value == "PLAY" then
			mode = value
			print("[AI] Режим: " .. mode)
			broadcastStatus()
		end
	elseif command == "SET_RUNNING" then
		running = (value == true)
		print("[AI] Работа: " .. (running and "ВКЛ" or "ПАУЗА"))
		broadcastStatus()
	elseif command == "SAVE" then
		saveBrain()
	elseif command == "RESET" then
		resetBrain()
	end
end)

-- 7. Загрузка памяти и главный цикл
loadBrain()

task.spawn(function()
	while true do
		if running then
			local players = Players:GetPlayers()
			local player = players[1]
			if player and player.Character then
				local character = player.Character
				local humanoid = character:FindFirstChildOfClass("Humanoid")
				if humanoid and humanoid.Health > 0 then
					local startTime = os.clock()

					while running and humanoid.Parent and humanoid.Health > 0 do
						local ctx = readGameContext(player)
						local state = getStateKey(ctx)
						local action = chooseAction(state)

						executeAction(player, character, action)
						task.wait(profile.stepDelay)

						local nextCtx = readGameContext(player)
						local nextState = getStateKey(nextCtx)

						local alive = humanoid.Parent ~= nil and humanoid.Health > 0
						local reward = alive and 0.2 or -10.0
						learnStep(state, action, reward, nextState)

						stats.totalSteps += 1
						if not alive then
							break
						end
					end

					local survived = os.clock() - startTime
					stats.episodes += 1
					if survived > stats.bestSurvivalTime then
						stats.bestSurvivalTime = survived
					end

					if mode == "TRAIN" and (stats.episodes % profile.saveEveryEpisodes == 0) then
						saveBrain()
					else
						broadcastStatus()
					end
				end
			end
		end
		task.wait(0.5)
	end
end)

game:BindToClose(function()
	if mode == "TRAIN" then
		saveBrain()
	end
end)
