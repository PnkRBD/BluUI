local _, BUI = ...

local TTS = {}
BUI.TTS = TTS

local DEFAULT_VOICE = -1

local voices = {}
local warned = false

-- the list can come back empty, so keep asking until it is not
local function Voices()
	if #voices == 0 then voices = C_VoiceChat.GetTtsVoices() end
	return voices
end

local function HasVoice(voiceID)
	for _, voice in ipairs(Voices()) do
		if voice.voiceID == voiceID then return true end
	end
	return false
end

-- the saved voice might not be on this computer
local function ResolveVoice(voiceID)
	if HasVoice(voiceID) then return voiceID end
	local standard = C_TTSSettings.GetVoiceOptionID(Enum.TtsVoiceType.Standard)
	return HasVoice(standard) and standard or Voices()[1].voiceID
end

function TTS.BuildVoiceDropdownItems()
	local items = { { value = DEFAULT_VOICE, text = 'Default Voice' } }
	for _, voice in ipairs(Voices()) do
		items[#items + 1] = { value = voice.voiceID, text = voice.name }
	end
	return items
end

function TTS.Speak(text)
	if type(text) ~= 'string' or BUI.Tools.IsSecretValue(text) or not text:match('%S') then return end
	if #Voices() == 0 then
		if not warned then BUI.Print('TTS: no system voices available.') end
		warned = true
		return
	end

	local general = BUI.GetDB().general
	C_VoiceChat.SpeakText(ResolveVoice(general.ttsVoice), text, C_TTSSettings.GetSpeechRate(), general.ttsVolume, true)
end

function TTS.Stop()
	C_VoiceChat.StopSpeakingText()
end

BUI.Events:Register('VOICE_CHAT_TTS_VOICES_UPDATE', 'TTS', function() voices = {} end)
