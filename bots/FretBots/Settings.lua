-- Dependencies
-- global debug flag
require 'bots.FretBots.Debug'
-- Other Flags
require 'bots.FretBots.Flags'
-- Timers
require 'bots.FretBots.Timers'
-- Utilities
require 'bots.FretBots.Utilities'
-- HeroSounds
require('bots.FretBots.HeroSounds')
local Customize
if GetScriptDirectory() == 'bots' then Customize = require('bots.FunLib.custom_loader')
else Customize = require( GetScriptDirectory()..'/FunLib/custom_loader' ) end
local Localization = require 'bots/FunLib/localization'
local Chat = require('bots.FretBots.Chat')
if not Customize.Fretbots then Customize.Fretbots = { } end

-- Submodules
local DifficultyModule = require('bots.FretBots.settings.difficulty')
local VotingModule = require('bots.FretBots.settings.voting')
local ChatCommandsModule = require('bots.FretBots.settings.chat_commands')

-- default difficulty if no one votes
local DefaultDifficulty  = Customize.Fretbots.Default_Difficulty   or  2     -- [0, 10]
local DefaultAllyScale   = Customize.Fretbots.Default_Ally_Scale   or  0.5   -- [0,  1]

Settings = nil

-- max scales to vote
local difficultyMax = 10
local allyScaleMax = 1
-- While the max difficulty can be 10+, if we use same max value for denominator later, it may decrease the difficulty.
local diffMaxDenominator = 10
-- can players freely enter cheating commands?
local allowPlayersToCheat = false

-- Instantiate ourself
if Settings == nil then
	Settings = dofile('bots.FretBots.SettingsDefault')
end
Settings.difficultyMax = difficultyMax
Settings.diffMaxDenominator = diffMaxDenominator
Settings.allowPlayersToCheat = allowPlayersToCheat

-- neutral item drop settings
AllNeutrals = dofile('bots.FretBots.SettingsNeutralItemTable')
AllNeutrals = AllNeutrals.items

if Customize and Customize.Fretbots then
	Settings.isPlaySounds = Customize.Fretbots.Play_Sounds
	Settings.isPlayerDeathSound = Customize.Fretbots.Player_Death_Sound
else
	Settings.isPlaySounds = Settings.isPlaySounds
	Settings.isPlayerDeathSound = Settings.isPlayerDeathSound
end

-- Private shared state passed to submodules (not exposed on global Settings)
local ctx = {
	-- Shared dependencies and configuration
	Customize = Customize,
	Localization = Localization,
	Chat = Chat,
	DefaultDifficulty = DefaultDifficulty,
	DefaultAllyScale = DefaultAllyScale,
	difficultyMax = difficultyMax,
	allyScaleMax = allyScaleMax,
	diffMaxDenominator = diffMaxDenominator,
	hostID = Utilities:GetHostPlayerID(),

	-- Timer names and announcement pacing
	settingsTimerName = 'settingsTimerName',
	localeTimerName = 'localeTimerName',
	postGameTimerName = 'postGameTimerName',
	announcementGap = 2,
	currentAnnouncePrintTime = 0,
	lastAnnouncePrintedTime = -2,
	numberAnnouncePrinted = 0,

	-- Mutable voting and locale state
	playerVoted = {},
	VotedDifficulties = {},
	isVotingClosed = (Customize.Fretbots.Allow_To_Vote == false) or false,
	isVotingOpened = false,
	numVotes = 0,
	maxVotes = DOTA_MAX_PLAYERS,
	votingTimeElapsed = -1,
	isVoteForAllyScale = false,
	selectLocaleTimeElapsed = -1,
	selectLocale = nil,
	isSelectLocaleOpen = false,

	-- Mutable cheat tracking state
	cheats = dofile('bots.FretBots.CheatList'),
	cheatedList = {},
	isRepurcussionTimerStarted = false,
}

DifficultyModule.Attach(Settings, ctx)
VotingModule.Attach(Settings, ctx)
ChatCommandsModule.Attach(Settings, ctx)

-- Don't run initialization until all players have loaded into the game.
-- I'm not sure if things like GetPlayerCount() track properly before this,
-- and am not willing to test since this facility is in place and is easier.
if not Flags.isSettingsInitialized then
	Utilities:RegsiterGameStateListener(Settings, 'InitializationTimer', DOTA_GAMERULES_STATE_HERO_SELECTION )
	Utilities:RegsiterGameStateListener(Settings, 'PostGameHandler', DOTA_GAMERULES_STATE_POST_GAME )
	Flags.isSettingsInitialized = true
end
