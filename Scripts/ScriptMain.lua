local TRIGGERS = {
    {
        className = "NECROMANCER",
        message = "ПРИЗОВИ ПРИСЛУЖНИКА",
    },
    {
        className = "DRUID",
        message = "ПРИЗОВИ ПИТОМЦА",
    },
}

local BLINK_MS = 450
local CHECK_MS = 500

local messageByClass = {}
for _, trigger in ipairs(TRIGGERS) do
    messageByClass[trigger.className] = trigger.message
end

local ANNOUNCE = mainForm and mainForm.wtAnnounce or nil
if not ANNOUNCE and mainForm and mainForm.GetChildChecked then
    local ok, widget = pcall(function() return mainForm:GetChildChecked("Announce", false) end)
    if ok then ANNOUNCE = widget end
end

local warning
local blinkElapsed = 0
local checkElapsed = 0
local shown = false
local started = false

local function ToWString(value)
    local out = {}
    local i = 1
    local length = string.len(value)
    while i <= length do
        local b1 = string.byte(value, i)
        if b1 == 208 and i < length then
            local b2 = string.byte(value, i + 1)
            if b2 == 129 then
                table.insert(out, string.char(168))
            elseif b2 >= 144 and b2 <= 191 then
                table.insert(out, string.char(b2 + 48))
            end
            i = i + 2
        elseif b1 == 209 and i < length then
            local b2 = string.byte(value, i + 1)
            if b2 == 145 then
                table.insert(out, string.char(184))
            elseif b2 >= 128 and b2 <= 143 then
                table.insert(out, string.char(b2 + 112))
            end
            i = i + 2
        else
            table.insert(out, string.char(b1))
            i = i + 1
        end
    end
    return userMods.ToWString(table.concat(out))
end

local function SetVisible(value)
    if shown == value or not ANNOUNCE then return end
    shown = value
    pcall(function() ANNOUNCE:Show(value) end)
end

local function GetClassName()
    if not (avatar and avatar.IsExist and avatar.IsExist()) then return nil end
    local ok, className = pcall(function() return avatar.GetClass() end)
    if ok and type(className) == "string" then return className end
    return nil
end

local function HasSummon(avatarId)
    local okPet, petId = pcall(function()
        return unit and unit.GetActivePet and unit.GetActivePet(avatarId)
    end)
    if okPet and petId then return true end

    local okFollowers, followers = pcall(function()
        return unit and unit.GetFollowers and unit.GetFollowers(avatarId)
    end)
    if okFollowers and type(followers) == "table" then
        for _, followerId in pairs(followers) do
            local okIsPet, isPet = pcall(function()
                return object and object.IsPet and object.IsPet(followerId)
            end)
            if okIsPet and isPet then return true end
        end
    end

    return false
end

local function HasActivePet()
    if not (avatar and avatar.GetId) then return true end
    local okId, avatarId = pcall(function() return avatar.GetId() end)
    if not okId or not avatarId then return true end
    return HasSummon(avatarId)
end

local function Update()
    local nextWarning
    local className = GetClassName()
    if className then
        nextWarning = messageByClass[className]
        if nextWarning and HasActivePet() then nextWarning = nil end
    end

    if warning == nextWarning then return end

    warning = nextWarning
    blinkElapsed = 0
    SetVisible(false)
    if not ANNOUNCE then return end
    if warning then
        pcall(function() ANNOUNCE:SetVal("value", ToWString(warning)) end)
    else
        pcall(function() ANNOUNCE:ClearValues() end)
    end
end

local function OnFrame(elapsedMs)
    local elapsed = tonumber(elapsedMs) or 0

    checkElapsed = checkElapsed + elapsed
    if checkElapsed >= CHECK_MS then
        checkElapsed = 0
        Update()
    end

    if not warning then
        SetVisible(false)
        return
    end

    blinkElapsed = blinkElapsed + elapsed
    if blinkElapsed >= BLINK_MS then
        blinkElapsed = blinkElapsed - BLINK_MS
        SetVisible(not shown)
    end
end

local function Start()
    if started then return end
    started = true
    pcall(function() mainForm:Show(true) end)
    if ANNOUNCE then pcall(function() ANNOUNCE:Show(false) end) end
    Update()
    pcall(function() common.RegisterFrameHandler(OnFrame, false) end)
end

if common and common.RegisterEventHandler then
    common.RegisterEventHandler(Update, "EVENT_AVATAR_CREATED")
    common.RegisterEventHandler(Update, "EVENT_ACTIVE_PET_CHANGED")
    common.RegisterEventHandler(Update, "EVENT_ACTIVE_PET_EXIST_CHANGED")
end
Start()
