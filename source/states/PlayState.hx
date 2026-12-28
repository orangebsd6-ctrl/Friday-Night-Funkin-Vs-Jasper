package states;

import backend.Highscore;
import backend.StageData;
import backend.WeekData;
import backend.Song;
import backend.Rating;

import flixel.FlxBasic;
import flixel.FlxObject;
import flixel.FlxSubState;
import flixel.util.FlxSort;
import flixel.util.FlxStringUtil;
import flixel.util.FlxSave;
import flixel.input.keyboard.FlxKey;
import flixel.animation.FlxAnimationController;
import lime.utils.Assets;
import openfl.utils.Assets as OpenFlAssets;
import openfl.events.KeyboardEvent;
import haxe.Json;

import cutscenes.DialogueBoxPsych;

import states.StoryMenuState;
import states.FreeplayState;
import states.editors.ChartingState;
import states.editors.CharacterEditorState;

import substates.PauseSubState;
import substates.GameOverSubstate;

#if !flash
import openfl.filters.ShaderFilter;
#end

import shaders.ErrorHandledShader;

import objects.VideoSprite;
import objects.Note.EventNote;
import objects.*;
import states.stages.*;
import states.stages.objects.*;

#if LUA_ALLOWED
import psychlua.*;
#else
import psychlua.LuaUtils;
import psychlua.HScript;
#end

#if HSCRIPT_ALLOWED
import psychlua.HScript.HScriptInfos;
import crowplexus.iris.Iris;
import crowplexus.hscript.Expr.Error as IrisError;
import crowplexus.hscript.Printer;
#end

/**
 * This is where all the Gameplay stuff happens and is managed
 *
 * here's some useful tips if you are making a mod in source:
 *
 * If you want to add your stage to the game, copy states/stages/Template.hx,
 * and put your stage code there, then, on PlayState, search for
 * "switch (curStage)", and add your stage to that list.
 *
 * If you want to code Events, you can either code it on a Stage file or on PlayState, if you're doing the latter, search for:
 *
 * "function eventPushed" - Only called *one time* when the game loads, use it for precaching events that use the same assets, no matter the values
 * "function eventPushedUnique" - Called one time per event, use it for precaching events that uses different assets based on its values
 * "function eventEarlyTrigger" - Used for making your event start a few MILLISECONDS earlier
 * "function triggerEvent" - Called when the song hits your event's timestamp, this is probably what you were looking for
**/
class PlayState extends MusicBeatState
{
	public static var STRUM_X = 42;
	public static var STRUM_X_MIDDLESCROLL = -278;

	public static var ratingStuff:Array<Dynamic> = [
		['Git Gud | F', 0.2], //From 0% to 19%
		['Ass | D', 0.4], //From 20% to 39%
		['Dinky | C', 0.5], //From 40% to 49%
		['Mediocre | B', 0.6], //From 50% to 59%
		['Cool | B+', 0.69], //From 60% to 68%
		['Coolio | A', 0.7], //69%
		['Peak | A+', 0.8], //From 70% to 79%
		['Peaky | S', 0.9], //From 80% to 89%
		['Peakypeak | S+', 1], //From 90% to 99%
		//['Perfect!!', 1] //The value on this one isn't used actually, since Perfect is always "1"
	];

	//event variables
	private var isCameraOnForcedPos:Bool = false;
	public var boyfriendMap:Map<String, Character> = new Map<String, Character>();
	public var dadMap:Map<String, Character> = new Map<String, Character>();
	public var gfMap:Map<String, Character> = new Map<String, Character>();

	#if HSCRIPT_ALLOWED
	public var hscriptArray:Array<HScript> = [];
	#end

	public var BF_X:Float = 770;
	public var BF_Y:Float = 100;
	public var DAD_X:Float = 100;
	public var DAD_Y:Float = 100;
	public var GF_X:Float = 400;
	public var GF_Y:Float = 130;

	public var songSpeedTween:FlxTween;
	public var songSpeed(default, set):Float = 1;
	public var songSpeedType:String = "multiplicative";
	public var noteKillOffset:Float = 350;

	public var playbackRate(default, set):Float = 1;

	public var boyfriendGroup:FlxSpriteGroup;
	public var dadGroup:FlxSpriteGroup;
	public var gfGroup:FlxSpriteGroup;
	public var extraChartCharacter:Character;
	public static var curStage:String = '';
	public static var stageUI(default, set):String = "normal";
	public static var uiPrefix:String = "";
	public static var uiPostfix:String = "";
	public static var isPixelStage(get, never):Bool;

	@:noCompletion
	static function set_stageUI(value:String):String
	{
		uiPrefix = uiPostfix = "";
		if (value != "normal")
		{
			uiPrefix = value.split("-pixel")[0].trim();
			if (value == "pixel" || value.endsWith("-pixel")) uiPostfix = "-pixel";
		}
		return stageUI = value;
	}

	@:noCompletion
	static function get_isPixelStage():Bool
		return stageUI == "pixel" || stageUI.endsWith("-pixel");

	public static var SONG:SwagSong = null;
	public static var isStoryMode:Bool = false;
	public static var storyWeek:Int = 0;
	public static var storyPlaylist:Array<String> = [];
	public static var storyDifficulty:Int = 1;

	public var spawnTime:Float = 2000;

	public var inst:FlxSound;
	public var vocals:FlxSound;
	public var opponentVocals:FlxSound;

	public var dad:Character = null;
	public var gf:Character = null;
	public var boyfriend:Character = null;

	public var notes:FlxTypedGroup<Note>;
	public var unspawnNotes:Array<Dynamic> = [];
	public var chartStreaming(default,null):Bool = false;
	public var nextChartNote(default,null):Int = 0;
	var chartNotePool:Array<Array<Note>> = [];
	var chartPoolEnabled:Bool = false;
	var chartPoolSkin:String;
	public var eventNotes:Array<EventNote> = [];

	public var camFollow:FlxObject;
	private static var prevCamFollow:FlxObject;

	public var strumLineNotes:FlxTypedGroup<StrumNote> = new FlxTypedGroup<StrumNote>();
	public var opponentStrums:FlxTypedGroup<StrumNote> = new FlxTypedGroup<StrumNote>();
	public var playerStrums:FlxTypedGroup<StrumNote> = new FlxTypedGroup<StrumNote>();
	public var grpNoteSplashes:FlxTypedGroup<NoteSplash> = new FlxTypedGroup<NoteSplash>();

	public var camZooming:Bool = false;
	public var camZoomingMult:Float = 1;
	public var camZoomingDecay:Float = 1;
	private var curSong:String = "";

	public var gfSpeed:Int = 1;
	var overhealState = new backend.Overheal();
	public var health(default, set):Float = 1;
	public var startingHealth:Null<Float> = null;
	public var chartTestMode:Bool = false;
	public var offlineRendering:Bool = false;
	public var characterFloat:backend.CharacterFloat = new backend.CharacterFloat();
	public function floatCharacter(name:String, enabled:Bool = true, height:Float = 35, speed:Float = 1, width:Float = 20):Bool
	{
		var actor:Character = switch(name.toLowerCase()) {case 'bf','boyfriend','player':boyfriend;case 'dad','opponent':dad;case 'gf','girlfriend','support':gf;case 'extra':extraChartCharacter;default:Std.isOfType(variables.get(name),Character) ? cast variables.get(name) : null;};
		return characterFloat.set(actor,enabled,height,speed,width);
	}
	public function updateFloatingCharacters(elapsed:Float):Void
	{
		characterFloat.update(elapsed);
		if(paused || inCutscene || isCameraOnForcedPos || freezeCamera || SONG == null || SONG.notes == null) return;
		var section = SONG.notes[curSection];
		if(section == null) return;
		var actor = section.gfSection ? gf : section.mustHitSection ? boyfriend : dad;
		if(!section.gfSection)actor=characterFloat.turnFocus(section.mustHitSection,actor,gf);
		if(actor == null || !characterFloat.contains(actor)) return;
		if(actor == gf)moveCameraToGirlfriend();else if(actor==dad || actor==boyfriend)moveCamera(actor==dad);
		else if(actor.isVSlice)camFollow.setPosition(backend.vslice.CharacterPlacement.focusX(actor,[0,0]),backend.vslice.CharacterPlacement.focusY(actor,[0,0]));
		else camFollow.setPosition(actor.getMidpoint().x+actor.cameraPosition[0],actor.getMidpoint().y+actor.cameraPosition[1]);
	}

	public function setStartingHealth(value:Float):Float
	{
		if(!Math.isFinite(value)) return health;
		startingHealth = FlxMath.bound(value, 0, ClientPrefs.data.overheal ? 4 : 2);
		health = startingHealth;
		return health;
	}
	public var combo:Int = 0;

	public var healthBar:Bar;
	var vSliceHealthBarBG:FlxSprite;
	var jasperHud:backend.ui.JasperHud;
	public var timeBar:Bar;
	var songPercent:Float = 0;

	public var ratingsData:Array<Rating> = Rating.loadDefault();
	var jasperTiming = backend.NoteHitStyle.isJasper();

	private var generatedMusic:Bool = false;
	public var endingSong:Bool = false;
	public var stayingAfterSong(default, null):Bool = false;
	public var startingSong:Bool = false;
	private var updateTime:Bool = true;
	public static var changedDifficulty:Bool = false;
	public static var chartingMode:Bool = false;

	//Gameplay settings
	public var healthGain:Float = 1;
	public var healthLoss:Float = 1;

	public var guitarHeroSustains:Bool = false;
	public var instakillOnMiss:Bool = false;
	public var cpuControlled:Bool = false;
	public var practiceMode:Bool = false;
	public var pressMissDamage:Float = 0.05;

	public var botplaySine:Float = 0;
	public var botplayTxt:FlxText;

	public var iconP1:HealthIcon;
	public var iconP2:HealthIcon;
	public var camHUD:FlxCamera;
	public var camGame:FlxCamera;
	public var camOther:FlxCamera;
	public var cameraSpeed:Float = 1;

	public var songScore:Int = 0;
	public var songHits:Int = 0;
	public var songMisses:Int = 0;
	public var scoreTxt:FlxText;
	var timeTxt:FlxText;
	var scoreTxtTween:FlxTween;
	var kadeWatermark:FlxText;
	var kadeJudgementCounter:FlxText;
	var kadeHitTimes:Array<Float> = [];
	var kadeBatchedHitTimes:Array<{time:Float,count:Int,?first:Float}> = [];
	var kadeCurrentNps:Int = 0;
	var kadePeakNps:Int = 0;
	var kadeNpsWatermark:Float = -1;
	var denseNpsBoundaries:Array<Float> = [];
	var nextDenseNpsBoundary:Int = 0;
	var codenameScoreTxt:FlxText;
	var codenameMissesTxt:FlxText;
	var codenameAccuracyTxt:FlxText;

	public static var campaignScore:Int = 0;
	public static var campaignMisses:Int = 0;
	public static var seenCutscene:Bool = false;
	public static var deathCounter:Int = 0;

	public var defaultCamZoom:Float = 1.05;
	var vsliceStage:StageFile;
	var vsliceEvents:backend.VSliceEvents;

	// how big to stretch the pixel art assets
	public static var daPixelZoom:Float = 6;
	private var singAnimations:Array<String> = ['singLEFT', 'singDOWN', 'singUP', 'singRIGHT'];

	public var inCutscene:Bool = false;
	public var skipCountdown:Bool = false;
	var songLength:Float = 0;

	public var boyfriendCameraOffset:Array<Float> = null;
	public var opponentCameraOffset:Array<Float> = null;
	public var girlfriendCameraOffset:Array<Float> = null;

	#if DISCORD_ALLOWED
	// Discord RPC variables
	var storyDifficultyText:String = "";
	var detailsText:String = "";
	var detailsPausedText:String = "";
	#end

	//Achievement shit
	var keysPressed:Array<Int> = [];
	var boyfriendIdleTime:Float = 0.0;
	var boyfriendIdled:Bool = false;

	// Lua shit
	public static var instance:PlayState;
	#if LUA_ALLOWED public var luaArray:Array<FunkinLua> = []; #end

	#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
	private var luaDebugGroup:FlxTypedGroup<psychlua.DebugLuaText>;
	#end
	public var introSoundsSuffix:String = '';

	// Less laggy controls
	private var keysArray:Array<String>;
	public var songName:String;

	// Callbacks for stages
	public var startCallback:Void->Void = null;
	public var stageFreeplayMode(default, null):Bool = false;
	public var endCallback:Void->Void = null;

	private static var _lastLoadedModDirectory:String = '';
	public static var nextReloadAll:Bool = false;
	override public function create()
	{
		spawnTime = backend.PerformanceSettings.noteSpawnLead();
		//trace('Playback Rate: ' + playbackRate);
		_lastLoadedModDirectory = Mods.currentModDirectory;
		Paths.clearStoredMemory();
		if(nextReloadAll)
		{
			Paths.clearUnusedMemory();
			Language.reloadPhrases();
		}
		nextReloadAll = false;

		startCallback = startCountdown;
		endCallback = endSong;

		// for lua
		instance = this;

		PauseSubState.songName = null; //Reset to default
		playbackRate = ClientPrefs.getGameplaySetting('songspeed');

		totalColumns = backend.MultiKey.count(SONG);
		keysArray = backend.MultiKey.actions(totalColumns);
		strumsBlocked = [for(i in 0...totalColumns) false];

		if(FlxG.sound.music != null)
			FlxG.sound.music.stop();

		// Gameplay settings
		healthGain = ClientPrefs.getGameplaySetting('healthgain');
		healthLoss = ClientPrefs.getGameplaySetting('healthloss');
		instakillOnMiss = ClientPrefs.getGameplaySetting('instakill');
		practiceMode = chartTestMode || ClientPrefs.getGameplaySetting('practice');
		// Rendering states enable autoplay before entering gameplay initialization.
		cpuControlled = chartTestMode || cpuControlled || ClientPrefs.getGameplaySetting('botplay');
		guitarHeroSustains = ClientPrefs.data.guitarHeroSustains;

		// var gameCam:FlxCamera = FlxG.camera;
		camGame = initPsychCamera();
		camHUD = new backend.ui.HudCamera();
		camOther = new FlxCamera();
		camHUD.bgColor.alpha = 0;
		camOther.bgColor.alpha = 0;

		FlxG.cameras.add(camHUD, false);
		FlxG.cameras.add(camOther, false);

		persistentUpdate = true;
		persistentDraw = true;

		Conductor.mapBPMChanges(SONG);
		Conductor.bpm = SONG.bpm;

		#if DISCORD_ALLOWED
		// String that contains the mode defined here so it isn't necessary to call changePresence for each mode
		storyDifficultyText = Difficulty.getString();

		if (isStoryMode)
			detailsText = "Story Mode: " + WeekData.getCurrentWeek().weekName;
		else
			detailsText = "Freeplay";

		// String for when the game is paused
		detailsPausedText = "Paused - " + detailsText;
		#end

		GameOverSubstate.resetVariables();
		songName = Paths.formatToSongPath(SONG.song);
		if(SONG.stage == null || SONG.stage.length < 1)
			SONG.stage = StageData.vanillaSongStage(Paths.formatToSongPath(Song.loadedSongName));

		curStage = SONG.stage;

		var stageData:StageFile = StageData.getStageFile(curStage);
		if(curStage == "bob-omb-battlefield" || (stageData.objects != null && Lambda.exists(stageData.objects, o -> o.type == "bobBattlefield")))
			battlefieldLayout = stageData;
		if(SONG.vsliceTimeChanges != null || stageData.vslice == true)
		{
			if(SONG.vsliceNoteStyle == 'pixel') stageData.stageUI = 'pixel';
			vsliceStage = stageData;
			if(!stageFreeplayMode) vsliceEvents = new backend.VSliceEvents(this, stageData);
			if(SONG.gfVersion == null || SONG.gfVersion == '' || SONG.gfVersion == 'invisible') stageData.hide_girlfriend = true;
		}
		defaultCamZoom = stageData.defaultZoom;

		stageUI = "normal";
		if (stageData.stageUI != null && stageData.stageUI.trim().length > 0)
			stageUI = stageData.stageUI;
		else if (stageData.isPixelStage == true) //Backward compatibility
			stageUI = "pixel";

		BF_X = stageData.boyfriend[0];
		BF_Y = stageData.boyfriend[1];
		GF_X = stageData.girlfriend[0];
		GF_Y = stageData.girlfriend[1];
		DAD_X = stageData.opponent[0];
		DAD_Y = stageData.opponent[1];

		if(stageData.camera_speed != null)
			cameraSpeed = stageData.camera_speed;

		boyfriendCameraOffset = stageData.camera_boyfriend;
		if(boyfriendCameraOffset == null) //Fucks sake should have done it since the start :rolling_eyes:
			boyfriendCameraOffset = [0, 0];

		opponentCameraOffset = stageData.camera_opponent;
		if(opponentCameraOffset == null)
			opponentCameraOffset = [0, 0];

		girlfriendCameraOffset = stageData.camera_girlfriend;
		if(girlfriendCameraOffset == null)
			girlfriendCameraOffset = [0, 0];

		boyfriendGroup = new FlxSpriteGroup(BF_X, BF_Y);
		dadGroup = new FlxSpriteGroup(DAD_X, DAD_Y);
		gfGroup = new FlxSpriteGroup(GF_X, GF_Y);

		if(stageData.vslice == true)
		{
			for(role in ['bf', 'dad', 'gf'])
			{
				var group = role == 'bf' ? boyfriendGroup : role == 'dad' ? dadGroup : gfGroup;
				var scroll = backend.vslice.Format.pair(backend.vslice.Format.field(backend.vslice.Format.field(stageData.vsliceCharacters, role), 'scroll'), 1, 1);
				group.scrollFactor.set(scroll[0], scroll[1]);
			}
		}

		// A stage with its own object list replaces the built-in scene with the same ID.
		if(stageData.vslice != true && (stageData.objects == null || stageData.objects.length == 0)) switch (curStage)
		{
			case 'stage': new StageWeek1(); 			//Week 1
			case 'spooky': new Spooky();				//Week 2
			case 'philly': new Philly();				//Week 3
			case 'limo': new Limo();					//Week 4
			case 'mall': new Mall();					//Week 5 - Cocoa, Eggnog
			case 'mallEvil': new MallEvil();			//Week 5 - Winter Horrorland
			case 'school': new School();				//Week 6 - Senpai, Roses
			case 'schoolEvil': new SchoolEvil();		//Week 6 - Thorns
			case 'tank': new Tank();					//Week 7 - Ugh, Guns, Stress
			case 'phillyStreets': new PhillyStreets(); 	//Weekend 1 - Darnell, Lit Up, 2Hot
			case 'phillyBlazin': new PhillyBlazin();	//Weekend 1 - Blazin
		}
		if(isPixelStage) introSoundsSuffix = '-pixel';

		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		luaDebugGroup = new FlxTypedGroup<psychlua.DebugLuaText>();
		luaDebugGroup.cameras = [camOther];
		add(luaDebugGroup);
		#end

		if (!stageData.hide_girlfriend)
		{
			if(SONG.gfVersion == null || SONG.gfVersion.length < 1) SONG.gfVersion = 'gf'; //Fix for the Chart Editor
			gf = new Character(0, 0, SONG.gfVersion);
			startCharacterPos(gf);
			if(stageData.vslice != true) gfGroup.scrollFactor.set(0.95, 0.95);
			gfGroup.add(gf);
		}

		dad = new Character(0, 0, SONG.player2);
		startCharacterPos(dad, true);
		dadGroup.add(dad);

		boyfriend = stageFreeplayMode ? new Character(0,0,SONG.player1,true) : backend.PlayerRoster.createGameplayCharacter(SONG.player1);
		startCharacterPos(boyfriend);
		boyfriendGroup.add(boyfriend);
		if(SONG.extraCharacter != null && SONG.extraCharacter.trim().length > 0)
		{
			var onPlayerSide = SONG.extraCharacterSide == 'Player';
			extraChartCharacter = new Character(0, 0, SONG.extraCharacter, onPlayerSide);
			startCharacterPos(extraChartCharacter, !onPlayerSide);
			extraChartCharacter.x += onPlayerSide ? -320 : 320;
			if(onPlayerSide) boyfriendGroup.add(extraChartCharacter);
			else dadGroup.add(extraChartCharacter);
		}
		
		if(stageData.objects != null && stageData.objects.length > 0)
		{
			var list:Map<String, FlxSprite> = StageData.addObjectsToState(stageData.objects, !stageData.hide_girlfriend ? gfGroup : null, dadGroup, boyfriendGroup, this);
			if(stageData.battlefieldGrounded == true && Std.isOfType(list.get('Battlefield Terrain'), objects.BattlefieldTerrain))
			{
				battlefieldTerrain = cast list.get('Battlefield Terrain');
				boyfriend.placeOnBattlefield(battlefieldTerrain,270);
				dad.placeOnBattlefield(battlefieldTerrain,350);
				if(gf != null) gf.placeOnBattlefield(battlefieldTerrain,330);
				if(extraChartCharacter != null) extraChartCharacter.placeOnBattlefield(battlefieldTerrain,300);
			}
			for (key => spr in list)
				if(!StageData.reservedNames.contains(key))
					variables.set(key, spr);
		}
		else
		{
			add(gfGroup);
			add(dadGroup);
			add(boyfriendGroup);
		}
		
		if(vsliceEvents != null) vsliceEvents.setup();

		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		// "SCRIPTS FOLDER" SCRIPTS
		if(!stageFreeplayMode) for (folder in Mods.directoriesWithFile(Paths.getSharedPath(), 'scripts/'))
			for (file in FileSystem.readDirectory(folder))
			{
				#if LUA_ALLOWED
				if(file.toLowerCase().endsWith('.lua'))
					new FunkinLua(folder + file);
				#end

				#if HSCRIPT_ALLOWED
				if(file.toLowerCase().endsWith('.hx'))
					initHScript(folder + file);
				#end
			}
		#end
			
		var camPos:FlxPoint = FlxPoint.get(girlfriendCameraOffset[0], girlfriendCameraOffset[1]);
		if(gf != null)
		{
			if(stageData.vslice == true)
			{
				camPos.set(backend.vslice.CharacterPlacement.focusX(gf, girlfriendCameraOffset), backend.vslice.CharacterPlacement.focusY(gf, girlfriendCameraOffset));
			}
			else
			{
				camPos.x += gf.getGraphicMidpoint().x + gf.cameraPosition[0];
				camPos.y += gf.getGraphicMidpoint().y + gf.cameraPosition[1];
			}
		}

		else if(stageData.vslice == true) camPos.set(backend.vslice.CharacterPlacement.focusX(dad, opponentCameraOffset), backend.vslice.CharacterPlacement.focusY(dad, opponentCameraOffset));

		if(dad.curCharacter.startsWith('gf') && (vsliceStage == null || vsliceStage.vslice != true)) {
			if(battlefieldTerrain == null) dad.setPosition(GF_X, GF_Y);
			if(gf != null)
				gf.visible = false;
		}
		
		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		// STAGE SCRIPTS
		#if LUA_ALLOWED startLuasNamed('stages/' + curStage + '.lua'); #end
		#if HSCRIPT_ALLOWED startHScriptsNamed('stages/' + curStage + '.hx'); #end

		// Character song hooks have no chart context in Stage Freeplay.
		if(!stageFreeplayMode)
		{
			if(gf != null) startCharacterScripts(gf.curCharacter);
			startCharacterScripts(dad.curCharacter);
			startCharacterScripts(boyfriend.curCharacter);
			if(extraChartCharacter != null) startCharacterScripts(extraChartCharacter.curCharacter);
		}
		#end

		uiGroup = new FlxSpriteGroup();
		comboGroup = new FlxSpriteGroup();
		noteGroup = new FlxTypedGroup<FlxBasic>();
		add(comboGroup);
		add(uiGroup);
		add(noteGroup);

		Conductor.songPosition = -Conductor.crochet * 5 + Conductor.offset;
		var showTime:Bool = (ClientPrefs.data.timeBarType != 'Disabled');
		timeTxt = new FlxText(STRUM_X + (FlxG.initialWidth / 2) - 248, 19, 400, "", 32);
		timeTxt.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		timeTxt.scrollFactor.set();
		timeTxt.alpha = 0;
		timeTxt.borderSize = 2;
		timeTxt.visible = updateTime = showTime;
		if(ClientPrefs.data.downScroll) timeTxt.y = FlxG.initialHeight - 44;
		if(ClientPrefs.data.timeBarType == 'Song Name') timeTxt.text = SONG.song;

		timeBar = new Bar(0, timeTxt.y + (timeTxt.height / 4), 'timeBar', function() return songPercent, 0, 1);
		timeBar.scrollFactor.set();
		timeBar.x = (FlxG.initialWidth - timeBar.width) / 2;
		timeBar.alpha = 0;
		timeBar.visible = showTime;
		uiGroup.add(timeBar);
		uiGroup.add(timeTxt);

		noteGroup.add(strumLineNotes);

		if(ClientPrefs.data.timeBarType == 'Song Name')
		{
			timeTxt.size = 24;
			timeTxt.y += 3;
		}

		generateSong();

		noteGroup.add(grpNoteSplashes);

		camFollow = new FlxObject();
		camFollow.setPosition(camPos.x, camPos.y);
		camPos.put();

		if (prevCamFollow != null)
		{
			camFollow = prevCamFollow;
			prevCamFollow = null;
		}
		if(battlefieldTerrain != null) camFollow.setPosition(640,360);
		add(camFollow);

		FlxG.camera.follow(camFollow, LOCKON, 0);
		FlxG.camera.zoom = defaultCamZoom;
		FlxG.camera.snapToTarget();

		FlxG.worldBounds.set(0, 0, FlxG.width, FlxG.height);
		moveCameraSection();

		healthBar = new Bar(0, FlxG.initialHeight * (!ClientPrefs.data.downScroll ? 0.89 : 0.11), ['H-Slice+JS', 'JS Engine'].contains(ClientPrefs.data.hudStyle) ? 'ui/engineStyles/healthBar' : 'healthBar', function() return health, 0, 2);
		healthBar.x = (FlxG.initialWidth - healthBar.width) / 2;
		healthBar.leftToRight = false;
		healthBar.scrollFactor.set();
		healthBar.visible = !ClientPrefs.data.hideHud;
		healthBar.alpha = ClientPrefs.data.healthBarAlpha;
		reloadHealthBarColors();
		vSliceHealthBarBG = new FlxSprite().loadGraphic(Paths.image('healthBarVslice'));
		vSliceHealthBarBG.scrollFactor.set();
		vSliceHealthBarBG.visible = false;
		vSliceHealthBarBG.alpha = ClientPrefs.data.healthBarAlpha;
		uiGroup.add(vSliceHealthBarBG);
		uiGroup.add(healthBar);

		iconP1 = backend.PlayerRoster.inMod(boyfriend.loadedMod, () -> new HealthIcon(boyfriend.healthIcon, true));
		iconP1.y = healthBar.y - 75;
		iconP1.visible = !ClientPrefs.data.hideHud;
		iconP1.alpha = ClientPrefs.data.healthBarAlpha;
		uiGroup.add(iconP1);

		iconP2 = new HealthIcon(dad.healthIcon, false);
		iconP2.y = healthBar.y - 75;
		iconP2.visible = !ClientPrefs.data.hideHud;
		iconP2.alpha = ClientPrefs.data.healthBarAlpha;
		uiGroup.add(iconP2);

		scoreTxt = new FlxText(0, healthBar.y + 40, FlxG.initialWidth, "", 20);
		scoreTxt.setFormat(Paths.font("vcr.ttf"), 20, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		scoreTxt.scrollFactor.set();
		scoreTxt.borderSize = 1.25;
		scoreTxt.visible = !ClientPrefs.data.hideHud;
		uiGroup.add(scoreTxt);

		botplayTxt = new FlxText(400, healthBar.y - 90, FlxG.initialWidth - 800, Language.getPhrase("Auto").toUpperCase(), 32);
		botplayTxt.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		botplayTxt.scrollFactor.set();
		botplayTxt.borderSize = 1.25;
		botplayTxt.visible = cpuControlled;
		uiGroup.add(botplayTxt);
		if(ClientPrefs.data.downScroll)
			botplayTxt.y = healthBar.y + 70;
		applyHudStyle();

		uiGroup.cameras = [camHUD];
		noteGroup.cameras = [camHUD];
		comboGroup.cameras = [camHUD];

		startingSong = true;

		#if LUA_ALLOWED
		for (notetype in noteTypes)
			startLuasNamed('custom_notetypes/' + notetype + '.lua');
		for (event in eventsPushed)
			startLuasNamed('custom_events/' + event + '.lua');
		#end

		#if HSCRIPT_ALLOWED
		for (notetype in noteTypes)
			startHScriptsNamed('custom_notetypes/' + notetype + '.hx');
		for (event in eventsPushed)
			startHScriptsNamed('custom_events/' + event + '.hx');
		#end
		noteTypes = null;
		eventsPushed = null;

		// SONG SPECIFIC SCRIPTS
		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		if(!stageFreeplayMode) for (folder in Mods.directoriesWithFile(Paths.getSharedPath(), 'data/$songName/'))
			for (file in FileSystem.readDirectory(folder))
			{
				#if LUA_ALLOWED
				if(file.toLowerCase().endsWith('.lua'))
					new FunkinLua(folder + file);
				#end

				#if HSCRIPT_ALLOWED
				if(file.toLowerCase().endsWith('.hx'))
					initHScript(folder + file);
				#end
			}
		#end

		if(eventNotes.length > 0)
		{
			for (event in eventNotes) event.strumTime -= eventEarlyTrigger(event);
			eventNotes.sort(sortByTime);
		}

		if(stageFreeplayMode) startCountdown();
		else if(cutscenes.TutorialOpening.shouldPlay(this)) tutorialOpening = new cutscenes.TutorialOpening(this,startCallback);
		else startCallback();
		RecalculateRating(false, false);

		if(!stageFreeplayMode)
		{
			FlxG.stage.addEventListener(KeyboardEvent.KEY_DOWN, onKeyPress);
			FlxG.stage.addEventListener(KeyboardEvent.KEY_UP, onKeyRelease);
		}

		//PRECACHING THINGS THAT GET USED FREQUENTLY TO AVOID LAGSPIKES
		if(ClientPrefs.data.hitsoundVolume > 0) Paths.sound('hitsound');
		if(!ClientPrefs.data.ghostTapping) for (i in 1...4) Paths.sound('missnote$i');
		Paths.image('alphabet');

		if (!stageFreeplayMode && PauseSubState.songName != null)
			Paths.music(PauseSubState.songName);
		else if(!stageFreeplayMode && Paths.formatToSongPath(ClientPrefs.data.pauseMusic) != 'none')
			Paths.music(Paths.formatToSongPath(ClientPrefs.data.pauseMusic));

		resetRPC();

		stagesFunc(function(stage:BaseStage) stage.createPost());
		callOnScripts('onCreatePost');
		
		if(backend.PerformanceSettings.splashLimit() != 0)
		{
			var splash = new NoteSplash();
			grpNoteSplashes.add(splash);
			splash.kill();
		}

		super.create();
		Paths.clearUnusedMemory();

		if(!stageFreeplayMode)
		{
			cacheCountdown();
			cachePopUpScore();
		}

		if(eventNotes.length < 1) checkEventNote();
	}

	function set_songSpeed(value:Float):Float
	{
		if(generatedMusic)
		{
			var ratio:Float = value / songSpeed; //funny word huh
			if(ratio != 1)
			{
				for (note in notes.members) note.resizeByRatio(ratio);
				if(!chartStreaming) for (note in unspawnNotes) note.resizeByRatio(ratio);
			}
		}
		songSpeed = value;
		noteKillOffset = Math.max(Conductor.stepCrochet, 350 / songSpeed * playbackRate);
		return value;
	}

	function set_playbackRate(value:Float):Float
	{
		#if FLX_PITCH
		if(generatedMusic)
		{
			vocals.pitch = value;
			opponentVocals.pitch = value;
			FlxG.sound.music.pitch = value;

			var ratio:Float = playbackRate / value; //funny word huh
			if(ratio != 1)
			{
				for (note in notes.members) note.resizeByRatio(ratio);
				if(!chartStreaming) for (note in unspawnNotes) note.resizeByRatio(ratio);
			}
		}
		playbackRate = value;
		FlxG.animationTimeScale = value;
		Conductor.offset = Reflect.hasField(PlayState.SONG, 'offset') ? (PlayState.SONG.offset / value) : 0;
		Conductor.safeZoneOffset = backend.NoteHitStyle.windowMs() * value;
		#if VIDEOS_ALLOWED
		if(videoCutscene != null && videoCutscene.videoSprite != null) videoCutscene.videoSprite.bitmap.rate = value;
		#end
		setOnScripts('playbackRate', playbackRate);
		#else
		playbackRate = 1.0; // ensuring -Crow
		#end
		return playbackRate;
	}

	#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
	public function addTextToDebug(text:String, color:FlxColor) {
		var newText:psychlua.DebugLuaText = luaDebugGroup.recycle(psychlua.DebugLuaText);
		newText.text = text;
		newText.color = color;
		newText.disableTime = 6;
		newText.alpha = 1;
		newText.setPosition(10, 8 - newText.height);

		luaDebugGroup.forEachAlive(function(spr:psychlua.DebugLuaText) {
			spr.y += newText.height + 2;
		});
		luaDebugGroup.add(newText);

		Sys.println(text);
	}
	#end

	public function reloadHealthBarColors() {
		healthBar.setColors(FlxColor.fromRGB(dad.healthColorArray[0], dad.healthColorArray[1], dad.healthColorArray[2]),
			FlxColor.fromRGB(boyfriend.healthColorArray[0], boyfriend.healthColorArray[1], boyfriend.healthColorArray[2]));
	}

	public function addCharacterToList(newCharacter:String, type:Int) {
		switch(type) {
			case 0:
				if(!boyfriendMap.exists(newCharacter)) {
					var newBoyfriend:Character = new Character(0, 0, newCharacter, true);
					boyfriendMap.set(newCharacter, newBoyfriend);
					boyfriendGroup.add(newBoyfriend);
					startCharacterPos(newBoyfriend);
					newBoyfriend.alpha = 0.00001;
					startCharacterScripts(newBoyfriend.curCharacter);
				}

			case 1:
				if(!dadMap.exists(newCharacter)) {
					var newDad:Character = new Character(0, 0, newCharacter);
					dadMap.set(newCharacter, newDad);
					dadGroup.add(newDad);
					startCharacterPos(newDad, true);
					newDad.alpha = 0.00001;
					startCharacterScripts(newDad.curCharacter);
				}

			case 2:
				if(gf != null && !gfMap.exists(newCharacter)) {
					var newGf:Character = new Character(0, 0, newCharacter);
					newGf.scrollFactor.set(0.95, 0.95);
					gfMap.set(newCharacter, newGf);
					gfGroup.add(newGf);
					startCharacterPos(newGf);
					newGf.alpha = 0.00001;
					startCharacterScripts(newGf.curCharacter);
				}
		}
	}

	function startCharacterScripts(name:String)
	{
		// Lua
		#if LUA_ALLOWED
		var doPush:Bool = false;
		var luaFile:String = 'characters/$name.lua';
		#if MODS_ALLOWED
		var replacePath:String = Paths.modFolders(luaFile);
		if(FileSystem.exists(replacePath))
		{
			luaFile = replacePath;
			doPush = true;
		}
		else
		{
			luaFile = Paths.getSharedPath(luaFile);
			if(FileSystem.exists(luaFile))
				doPush = true;
		}
		#else
		luaFile = Paths.getSharedPath(luaFile);
		if(Assets.exists(luaFile)) doPush = true;
		#end

		if(doPush)
		{
			for (script in luaArray)
			{
				if(script.scriptName == luaFile)
				{
					doPush = false;
					break;
				}
			}
			if(doPush) new FunkinLua(luaFile);
		}
		#end

		// HScript
		#if HSCRIPT_ALLOWED
		var doPush:Bool = false;
		var scriptFile:String = 'characters/' + name + '.hx';
		#if MODS_ALLOWED
		var replacePath:String = Paths.modFolders(scriptFile);
		if(FileSystem.exists(replacePath))
		{
			scriptFile = replacePath;
			doPush = true;
		}
		else
		#end
		{
			scriptFile = Paths.getSharedPath(scriptFile);
			if(FileSystem.exists(scriptFile))
				doPush = true;
		}

		if(doPush)
		{
			if(Iris.instances.exists(scriptFile))
				doPush = false;

			if(doPush) initHScript(scriptFile);
		}
		#end
	}

	public function getLuaObject(tag:String):Dynamic
		return variables.get(tag);

	var battlefieldLayout:StageFile;
	var battlefieldTerrain:objects.BattlefieldTerrain;
	function startCharacterPos(char:Character, ?gfCheck:Bool = false) {
		if(battlefieldLayout != null)
			char.battlefieldDepth = StageData.battlefieldDepth(char.isPlayer ? battlefieldLayout.boyfriend : gfCheck ? battlefieldLayout.opponent : battlefieldLayout.girlfriend);
		if(battlefieldTerrain != null)
			char.placeOnBattlefield(battlefieldTerrain,char.isPlayer ? 270 : gfCheck ? 350 : 330);
		if(vsliceStage != null && vsliceStage.vslice == true)
		{
			var role = char.isPlayer ? 'bf' : gfCheck ? 'dad' : 'gf';
			var data:Dynamic = backend.vslice.Format.field(vsliceStage.vsliceCharacters, role);
			var group = role == 'bf' ? boyfriendGroup : role == 'dad' ? dadGroup : gfGroup;
			var grouped = group != null && group.members.indexOf(char) >= 0;
			backend.vslice.CharacterPlacement.place(char, data, grouped ? group.x : 0, grouped ? group.y : 0);
			return;
		}
		if(gfCheck && (battlefieldLayout == null || battlefieldLayout.battlefieldGrounded != true) && char.curCharacter.startsWith('gf')) { //IF DAD IS GIRLFRIEND, HE GOES TO HER POSITION
			char.setPosition(GF_X, GF_Y);
			char.scrollFactor.set(0.95, 0.95);
			char.danceEveryNumBeats = 2;
		}
		char.x += char.positionArray[0];
		char.y += char.positionArray[1];
	}

	public var videoCutscene:VideoSprite = null;
	public function startVideo(name:String, forMidSong:Bool = false, canSkip:Bool = true, loop:Bool = false, playOnLoad:Bool = true)
	{
		#if VIDEOS_ALLOWED
		inCutscene = !forMidSong;
		canPause = forMidSong;

		var foundFile:Bool = false;
		var fileName:String = Paths.video(name);

		#if sys
		if (FileSystem.exists(fileName))
		#else
		if (OpenFlAssets.exists(fileName))
		#end
		foundFile = true;

		if (foundFile)
		{
			videoCutscene = new VideoSprite(fileName, forMidSong, canSkip, loop);
			if(forMidSong) videoCutscene.videoSprite.bitmap.rate = playbackRate;

			// Finish callback
			if (!forMidSong)
			{
				function onVideoEnd()
				{
					if (!isDead && generatedMusic && PlayState.SONG.notes[Std.int(curStep / 16)] != null && !endingSong && !isCameraOnForcedPos)
					{
						moveCameraSection();
						FlxG.camera.snapToTarget();
					}
					videoCutscene = null;
					canPause = true;
					inCutscene = false;
					startAndEnd();
				}
				videoCutscene.finishCallback = onVideoEnd;
				videoCutscene.onSkip = onVideoEnd;
			}
			if (GameOverSubstate.instance != null && isDead) GameOverSubstate.instance.add(videoCutscene);
			else add(videoCutscene);

			if (playOnLoad)
				videoCutscene.play();
			return videoCutscene;
		}
		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		else addTextToDebug("Video not found: " + fileName, FlxColor.RED);
		#else
		else FlxG.log.error("Video not found: " + fileName);
		#end
		#else
		FlxG.log.warn('Platform not supported!');
		startAndEnd();
		#end
		return null;
	}

	function startAndEnd()
	{
		if(endingSong)
			endSong();
		else
			startCountdown();
	}

	var dialogueCount:Int = 0;
	var baseDialoguePlayed:Bool = false;
	public var psychDialogue:DialogueBoxPsych;
	var tutorialOpening:cutscenes.TutorialOpening;
	var dialoguePausedSong=false;
	var dialogueCanPause=false;
	var dialogueView:cutscenes.DialogueView;
	//You don't have to add a song, just saying. You can just do "startDialogue(DialogueBoxPsych.parseDialogue(Paths.json(songName + '/dialogue')))" and it should load dialogue.json
	public function startDialogue(dialogueFile:DialogueFile, ?song:String = null):Void
	{
		if(psychDialogue != null || isDead) return;
		dialogueFile = DialogueBoxPsych.normalize(dialogueFile);
		if(dialogueFile.dialogue.length == 0) {startAndEnd();return;}
		inCutscene = true; dialogueCanPause = canPause; canPause = false;
		dialogueView = new cutscenes.DialogueView([uiGroup,comboGroup,noteGroup]);
		dialoguePausedSong = startedCountdown && !startingSong && !endingSong && !paused;
		if(dialoguePausedSong)
		{
			paused = true; FlxG.sound.music.pause(); vocals.pause(); opponentVocals.pause();
			if(vsliceEvents != null) vsliceEvents.pause();
		}
		var current = psychDialogue = new DialogueBoxPsych(dialogueFile,song);
		current.finishThing = function()
		{
			remove(current); psychDialogue = null; inCutscene = false; canPause = dialogueCanPause;
			if(dialogueView != null) {dialogueView.restore();dialogueView=null;}
			if(dialoguePausedSong)
			{
				dialoguePausedSong = false; paused = false; resyncVocals();
				if(vsliceEvents != null) vsliceEvents.resume();
			}
			else startAndEnd();
		};
		current.nextDialogueThing = startNextDialogue; current.skipDialogueThing = skipDialogue;
		current.cameras = [camHUD]; add(current);
	}

	var startTimer:FlxTimer;
	var finishTimer:FlxTimer = null;

	// For being able to mess with the sprites on Lua
	public var countdownReady:FlxSprite;
	public var countdownSet:FlxSprite;
	public var countdownGo:FlxSprite;
	public static var startOnTime:Float = 0;

	function cacheCountdown()
	{
		var introAssets:Map<String, Array<String>> = new Map<String, Array<String>>();
		var introImagesArray:Array<String> = switch(stageUI) {
			case "pixel": ['pixelUI/ready-pixel', 'pixelUI/set-pixel', 'pixelUI/date-pixel'];
			case "normal": ["ready", "set" ,"go"];
			default: ['${uiPrefix}UI/ready${uiPostfix}', '${uiPrefix}UI/set${uiPostfix}', '${uiPrefix}UI/go${uiPostfix}'];
		}
		introAssets.set(stageUI, introImagesArray);
		var introAlts:Array<String> = introAssets.get(stageUI);
		for (asset in introAlts) Paths.image(asset);

		Paths.sound('intro3' + introSoundsSuffix);
		Paths.sound('intro2' + introSoundsSuffix);
		Paths.sound('intro1' + introSoundsSuffix);
		Paths.sound('introGo' + introSoundsSuffix);
	}

	public function startCountdown()
	{
		// Stage intros call this when they finish; show the story scene exactly once before notes start.
		if(!startedCountdown && !baseDialoguePlayed && psychDialogue == null && cutscenes.BaseGameDialogue.shouldPlay(this))
		{
			baseDialoguePlayed = true;
			var conversation = cutscenes.BaseGameDialogue.load(SONG.song);
			if(conversation.dialogue.length > 0) {startDialogue(conversation);return false;}
		}
		if(startedCountdown) {
			callOnScripts('onStartCountdown');
			return false;
		}

		seenCutscene = true;
		inCutscene = false;
		var ret:Dynamic = callOnScripts('onStartCountdown', null, true);
		if(ret != LuaUtils.Function_Stop) {
			var scriptedCountdown = vsliceEvents != null && vsliceEvents.skipCountdown();
			var quickStart = usesFreeplayChangers() && ClientPrefs.getGameplaySetting('skipFreeplayCountdown') == true;
			if (skipCountdown || startOnTime > 0 || scriptedCountdown || quickStart) skipArrowStartTween = true;

			canPause = true;
			generateStaticArrows(0);
			generateStaticArrows(1);
			for (i in 0...playerStrums.length) {
				setOnScripts('defaultPlayerStrumX' + i, playerStrums.members[i].x);
				setOnScripts('defaultPlayerStrumY' + i, playerStrums.members[i].y);
			}
			for (i in 0...opponentStrums.length) {
				setOnScripts('defaultOpponentStrumX' + i, opponentStrums.members[i].x);
				setOnScripts('defaultOpponentStrumY' + i, opponentStrums.members[i].y);
				//if(ClientPrefs.data.middleScroll) opponentStrums.members[i].visible = false;
			}

			startedCountdown = true;
			Conductor.songPosition = -Conductor.crochet * 5 + Conductor.offset;
			setOnScripts('startedCountdown', true);
			callOnScripts('onCountdownStarted');

			var swagCounter:Int = 0;
			if (startOnTime > 0) {
				clearNotesBefore(startOnTime);
				setSongTime(startOnTime - 350);
				return true;
			}
			else if(scriptedCountdown || quickStart)
			{
				Conductor.songPosition = Conductor.offset;
				return true;
			}
			else if (skipCountdown)
			{
				setSongTime(0);
				return true;
			}
			moveCameraSection();

			startTimer = new FlxTimer().start(Conductor.crochet / 1000 / playbackRate, function(tmr:FlxTimer)
			{
				characterBopper(tmr.loopsLeft);

				var introAssets:Map<String, Array<String>> = new Map<String, Array<String>>();
				var introImagesArray:Array<String> = switch(stageUI) {
					case "pixel": ['pixelUI/ready-pixel', 'pixelUI/set-pixel', 'pixelUI/date-pixel'];
					case "normal": ["ready", "set" ,"go"];
					default: ['${uiPrefix}UI/ready${uiPostfix}', '${uiPrefix}UI/set${uiPostfix}', '${uiPrefix}UI/go${uiPostfix}'];
				}
				introAssets.set(stageUI, introImagesArray);

				var introAlts:Array<String> = introAssets.get(stageUI);
				var antialias:Bool = (ClientPrefs.data.antialiasing && !isPixelStage);
				var tick:Countdown = THREE;

				switch (swagCounter)
				{
					case 0:
						FlxG.sound.play(Paths.sound('intro3' + introSoundsSuffix), 0.6);
						tick = THREE;
					case 1:
						countdownReady = createCountdownSprite(introAlts[0], antialias);
						FlxG.sound.play(Paths.sound('intro2' + introSoundsSuffix), 0.6);
						tick = TWO;
					case 2:
						countdownSet = createCountdownSprite(introAlts[1], antialias);
						FlxG.sound.play(Paths.sound('intro1' + introSoundsSuffix), 0.6);
						tick = ONE;
					case 3:
						countdownGo = createCountdownSprite(introAlts[2], antialias);
						FlxG.sound.play(Paths.sound('introGo' + introSoundsSuffix), 0.6);
						tick = GO;
					case 4:
						tick = START;
				}

				if(!skipArrowStartTween)
				{
					notes.forEachAlive(function(note:Note) {
						if(ClientPrefs.data.opponentStrums || note.mustPress)
						{
							note.copyAlpha = false;
							note.alpha = note.multAlpha;
							if(ClientPrefs.data.middleScroll && !note.mustPress)
								note.alpha *= backend.ArrowLayout.opponentAlpha(ClientPrefs.data.arrowLayout, true, true);
						}
					});
				}

				stagesFunc(function(stage:BaseStage) stage.countdownTick(tick, swagCounter));
				callOnLuas('onCountdownTick', [swagCounter]);
				callOnHScript('onCountdownTick', [tick, swagCounter]);

				swagCounter += 1;
			}, 5);
		}
		return true;
	}

	inline private function createCountdownSprite(image:String, antialias:Bool):FlxSprite
	{
		var spr:FlxSprite = new FlxSprite().loadGraphic(Paths.image(image));
		spr.cameras = [camHUD];
		spr.scrollFactor.set();
		spr.updateHitbox();

		if (PlayState.isPixelStage)
			spr.setGraphicSize(Std.int(spr.width * daPixelZoom));

		spr.setPosition((FlxG.initialWidth - spr.width) / 2, (FlxG.initialHeight - spr.height) / 2);
		spr.antialiasing = antialias;
		insert(members.indexOf(noteGroup), spr);
		FlxTween.tween(spr, {/*y: spr.y + 100,*/ alpha: 0}, Conductor.crochet / 1000, {
			ease: FlxEase.cubeInOut,
			onComplete: function(twn:FlxTween)
			{
				remove(spr);
				spr.destroy();
			}
		});
		return spr;
	}

	public function addBehindGF(obj:FlxBasic)
	{
		insert(members.indexOf(gfGroup), obj);
	}
	public function addBehindBF(obj:FlxBasic)
	{
		insert(members.indexOf(boyfriendGroup), obj);
	}
	public function addBehindDad(obj:FlxBasic)
	{
		insert(members.indexOf(dadGroup), obj);
	}

	public function clearNotesBefore(time:Float)
	{
		var i:Int = unspawnNotes.length - 1;
		if(chartStreaming)
		{
			while(nextChartNote < unspawnNotes.length)
			{
				var pending:backend.ChartNote = unspawnNotes[nextChartNote];
				if(pending != null && pending.strumTime - 350 >= time) break;
				if(pending != null) pending.discarded=true;
				nextChartNote++;
			}
		}
		else while(i >= 0)
		{
			var note:Note = unspawnNotes[i];
			if(note.strumTime - 350 < time) {note.kill();unspawnNotes.splice(i,1);note.destroy();}
			i--;
		}

		i = notes.length - 1;
		while (i >= 0) {
			var daNote:Note = notes.members[i];
			if(daNote.strumTime - 350 < time)
			{
				daNote.active = false;
				daNote.visible = false;
				daNote.ignoreNote = true;
				invalidateNote(daNote);
			}
			--i;
		}
	}

	// fun fact: Dynamic Functions can be overriden by just doing this
	// `updateScore = function(miss:Bool = false) { ... }
	// its like if it was a variable but its just a function!
	// cool right? -Crow
	public dynamic function updateScore(miss:Bool = false, scoreBop:Bool = true)
	{
		var ret:Dynamic = callOnScripts('preUpdateScore', [miss], true);
		if (ret == LuaUtils.Function_Stop)
			return;

		updateScoreText();
		if (!miss && !cpuControlled && scoreBop)
			doScoreBop();

		callOnScripts('onUpdateScore', [miss]);
	}

	public dynamic function updateScoreText()
	{
		var percent:String = totalPlayed != 0 ? '${CoolUtil.floorDecimal(ratingPercent * 100, 2)}%' : 'N/A';
		var rating:String = Language.getPhrase('rating_$ratingName', ratingName);
		if(totalPlayed != 0) rating += ' ($percent) - ' + Language.getPhrase(ratingFC);

		var score = formatCounter(songScore);
		var misses = formatCounter(songMisses);
		var count = formatCounter(combo);
		var nps = formatCounter(kadeCurrentNps);
		var peakNps = formatCounter(kadePeakNps);
		switch(ClientPrefs.data.hudStyle)
		{
			case 'V-Slice':
				scoreTxt.text = 'Score: $score';
			case 'Forever':
				scoreTxt.text='Score: $score  •  Accuracy: $percent  •  Combo Breaks: $misses  •  Rank: '+backend.ui.AccuracyRank.forever(totalPlayed==0?-1:ratingPercent);
			case 'FPS Plus':
				scoreTxt.text='Score:$score | Misses:$misses | Accuracy:$percent';
			case 'Kade':
				scoreTxt.text = 'Score: $score  |  Misses: $misses  |  Accuracy: $percent  |  NPS: $nps (Peak $peakNps)  |  $rating';
			case 'H-Slice+JS':
				scoreTxt.text = cpuControlled ? 'Notes: $count | HP: ${CoolUtil.floorDecimal(health * 50, 2)} %' : 'Score: $score | Misses: $misses | Rating: $rating | HP: ${CoolUtil.floorDecimal(health * 50, 2)} %';
			case 'JS Engine':
				scoreTxt.text = cpuControlled ? 'Bot Score: $score | Bot Combo: $count | Bot NPS/Max: $nps/$peakNps | Botplay Mode' : 'Score: $score | Misses: $misses | Combo: $count | NPS/Max: $nps/$peakNps | Rating: $rating';
			case 'Codename':
				scoreTxt.text = '';
			case _:
				if(!instakillOnMiss) scoreTxt.text = Language.getPhrase('score_text', 'Score: {1} | Misses: {2} | Rating: {3}', [score, misses, rating]);
				else scoreTxt.text = Language.getPhrase('score_text_instakill', 'Score: {1} | Rating: {2}', [score, rating]);
		}
		refreshStyleHudStats(percent);
	}

	public dynamic function fullComboFunction()
	{
		var sicks:Int = ratingsData[0].hits;
		var goods:Int = ratingsData[1].hits;
		var bads:Int = ratingsData[2].hits;
		var shits:Int = ratingsData[3].hits;

		ratingFC = "";
		if(songMisses == 0)
		{
			if (bads > 0 || shits > 0) ratingFC = 'FC';
			else if (goods == 1 && sicks > 0) ratingFC = 'BF';
			else if (goods > 0) ratingFC = 'GFC';
			else if (sicks > 0) ratingFC = 'SFC/PFC';
		}
		else {
			if (songMisses == 1) ratingFC = 'MF';
			else if (songMisses < 5) ratingFC = 'U5';
			else if (songMisses < 10) ratingFC = 'SDCB';
			else ratingFC = 'Clear';
		}
	}

	public function doScoreBop():Void {
		if(!ClientPrefs.data.scoreZoom)
			return;

		if(scoreTxtTween != null)
			scoreTxtTween.cancel();

		scoreTxt.scale.x = 1.075;
		scoreTxt.scale.y = 1.075;
		scoreTxtTween = FlxTween.tween(scoreTxt.scale, {x: 1, y: 1}, 0.2, {
			onComplete: function(twn:FlxTween) {
				scoreTxtTween = null;
			}
		});
	}

	public function setSongTime(time:Float)
	{
		FlxG.sound.music.pause();
		vocals.pause();
		opponentVocals.pause();

		FlxG.sound.music.time = time - Conductor.offset;
		#if FLX_PITCH FlxG.sound.music.pitch = playbackRate; #end
		FlxG.sound.music.play();

		syncVocal(0, time - Conductor.offset);
		syncVocal(1, time - Conductor.offset);
		Conductor.songPosition = time;
	}

	var pendingVocalStart:Array<Bool> = [false, false];
	function syncVocal(side:Int, instrumentalTime:Float):Void
	{
		var voice = side == 0 ? vocals : opponentVocals;
		var offset = backend.vslice.Format.number(side == 0 ? SONG.vslicePlayerVocalOffset : SONG.vsliceOpponentVocalOffset);
		var time = instrumentalTime - offset;
		pendingVocalStart[side] = time < 0;
		if(time < 0 || time >= voice.length) {voice.pause(); return;}
		voice.time = time;
		#if FLX_PITCH voice.pitch = playbackRate; #end
		voice.play();
	}

	public function startNextDialogue() {
		dialogueCount++;
		callOnScripts('onNextDialogue', [dialogueCount]);
	}

	public function skipDialogue() {
		callOnScripts('onSkipDialogue', [dialogueCount]);
	}

	function startSong():Void
	{
		startingSong = false;
		if(startingHealth != null) health = startingHealth;

		@:privateAccess
		FlxG.sound.playMusic(inst._sound, 1, false);
		#if FLX_PITCH FlxG.sound.music.pitch = playbackRate; #end
		FlxG.sound.music.onComplete = finishSong.bind();
		vocals.play();
		opponentVocals.play();

		setSongTime(Math.max(0, startOnTime - 500) + Conductor.offset);
		startOnTime = 0;

		if(paused) {
			//trace('Oopsie doopsie! Paused sound');
			FlxG.sound.music.pause();
			vocals.pause();
			opponentVocals.pause();
		}

		stagesFunc(function(stage:BaseStage) stage.startSong());

		// Song duration in a float, useful for the time left feature
		songLength = FlxG.sound.music.length;
		FlxTween.tween(timeBar, {alpha: 1}, 0.5, {ease: FlxEase.circOut});
		FlxTween.tween(timeTxt, {alpha: 1}, 0.5, {ease: FlxEase.circOut});

		#if DISCORD_ALLOWED
		// Updating Discord Rich Presence (with Time Left)
		if(autoUpdateRPC) DiscordClient.changePresence(detailsText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter(), true, songLength);
		#end
		setOnScripts('songLength', songLength);
		if(vsliceEvents != null) vsliceEvents.songStart();
		callOnScripts('onSongStart');
	}

	private var noteTypes:Array<String> = [];
	private var eventsPushed:Array<String> = [];
	private var totalColumns: Int = 4;

	public function generateSong():Void
	{
		// FlxG.log.add(ChartParser.parse());
		songSpeed = PlayState.SONG.speed;
		songSpeedType = ClientPrefs.getGameplaySetting('scrolltype');
		switch(songSpeedType)
		{
			case "multiplicative":
				songSpeed = SONG.speed * ClientPrefs.getGameplaySetting('scrollspeed');
			case "constant":
				songSpeed = ClientPrefs.getGameplaySetting('scrollspeed');
		}

		var songData = SONG;
		Conductor.bpm = songData.bpm;

		curSong = songData.song;

		vocals = new FlxSound();
		opponentVocals = new FlxSound();
		try
		{
			if (songData.needsVoices)
			{
				var playerVocals = Paths.voices(songData.song, (boyfriend.vocalsFile == null || boyfriend.vocalsFile.length < 1) ? 'Player' : boyfriend.vocalsFile);
				vocals.loadEmbedded(playerVocals != null ? playerVocals : Paths.voices(songData.song));
				
				var oppVocals = Paths.voices(songData.song, (dad.vocalsFile == null || dad.vocalsFile.length < 1) ? 'Opponent' : dad.vocalsFile);
				if(oppVocals != null && oppVocals.length > 0) opponentVocals.loadEmbedded(oppVocals);
			}
		}
		catch (e:Dynamic) {}

		#if FLX_PITCH
		vocals.pitch = playbackRate;
		opponentVocals.pitch = playbackRate;
		#end
		FlxG.sound.list.add(vocals);
		FlxG.sound.list.add(opponentVocals);

		inst = new FlxSound();
		try
		{
			inst.loadEmbedded(Paths.inst(songData.song));
		}
		catch (e:Dynamic) {}
		FlxG.sound.list.add(inst);

		notes = new objects.NoteGroup();
		noteGroup.add(notes);

		try
		{
			var eventsChart:SwagSong = Song.getChart('events', songName, true);
			if(eventsChart != null)
				for (event in eventsChart.events) //Event Notes
					for (i in 0...event[1].length)
						makeEvent(event, i);
		}
		catch(e:Dynamic) {}

		chartStreaming = backend.LargeChart.needed(SONG);
		nextChartNote = 0;
		if(chartStreaming)
		{
			var compiled = backend.LargeChart.build(SONG,totalColumns);
			unspawnNotes = cast compiled.notes;
			if(SONG.jasperNoteRuns != null)
			{
				for(run in backend.DenseNoteRuns.read(SONG.jasperNoteRuns,totalColumns))
					if(run.lane < totalColumns) denseNpsBoundaries.push(run.start+(run.count-1)*run.interval+ClientPrefs.data.noteOffset);
				denseNpsBoundaries.sort((a,b) -> a < b ? -1 : a > b ? 1 : 0);
			}
			for(type in compiled.types) if(!noteTypes.contains(type)) noteTypes.push(type);
			trace('Large chart: ' + unspawnNotes.length + ' pending records, ' + compiled.duplicates + ' duplicates removed.');
		}
		else
		{
		var oldNote:Note = null;
		var sectionsData:Array<SwagSection> = PlayState.SONG.notes;
		// Compare only chart heads in the same millisecond (including epsilon
		// across a bucket boundary). Sustain segments belong to their head.
		var headsByTime:Map<Int, Array<Note>> = [];
		var replaced:Map<Note,Bool> = [];
		var ghostNotesCaught:Int = 0;
		var daBpm:Float = Conductor.bpm;
	
		for (section in sectionsData)
		{
			if (section.changeBPM != null && section.changeBPM && section.bpm != null && daBpm != section.bpm)
				daBpm = section.bpm;

			for (i in 0...section.sectionNotes.length)
			{
				final songNotes: Array<Dynamic> = section.sectionNotes[i];
				if(songNotes == null || songNotes.length < 3 || songNotes[1] < 0 || songNotes[1] >= totalColumns*2 || songNotes[1] != Math.floor(songNotes[1])) continue;
				var spawnTime: Float = songNotes[0];
				var noteColumn: Int = Std.int(songNotes[1] % totalColumns);
				var holdLength: Float = songNotes[2];
				var noteType:String = backend.LargeChart.noteType(songNotes[3]);
				if (Math.isNaN(holdLength))
					holdLength = 0.0;

				var gottaHitNote:Bool = (songNotes[1] < totalColumns);

				if (i != 0)
				{
					for (bucket in Math.floor(spawnTime-FlxMath.EPSILON)...(Math.floor(spawnTime+FlxMath.EPSILON)+1))
					{
						var heads=headsByTime.get(bucket);
						if(heads==null) continue;
						for(head in heads)
							if(!replaced.exists(head) && head.noteData==noteColumn && head.mustPress==gottaHitNote
								&& head.noteType==noteType && Math.abs(spawnTime-(head.strumTime-ClientPrefs.data.noteOffset))<FlxMath.EPSILON)
							{
								replaced.set(head,true);
								for(tail in head.tail) replaced.set(tail,true);
								ghostNotesCaught++;
							}
					}
				}

				var swagNote:Note = new Note(spawnTime, noteColumn, oldNote);
				var isAlt: Bool = section.altAnim && !gottaHitNote;
				swagNote.gfNote = (section.gfSection && gottaHitNote == section.mustHitSection);
				swagNote.animSuffix = isAlt ? "-alt" : "";
				swagNote.mustPress = gottaHitNote;
				swagNote.sustainLength = holdLength;
				swagNote.noteType = noteType;
				swagNote.vsliceParams = Std.isOfType(songNotes[4], Array) ? cast songNotes[4] : null;
	
				swagNote.scrollFactor.set();
				unspawnNotes.push(swagNote);
				var bucket=Math.floor(spawnTime);
				var heads=headsByTime.get(bucket);
				if(heads==null) { heads=[]; headsByTime.set(bucket,heads); }
				heads.push(swagNote);

				var curStepCrochet:Float = 60 / daBpm * 1000 / 4.0;
				final roundSus:Int = Math.round(swagNote.sustainLength / curStepCrochet);
				if(roundSus > 0)
				{
					for (susNote in 0...roundSus)
					{
						oldNote = unspawnNotes[Std.int(unspawnNotes.length - 1)];

						var sustainNote:Note = new Note(spawnTime + (curStepCrochet * susNote), noteColumn, oldNote, true);
						sustainNote.animSuffix = swagNote.animSuffix;
						sustainNote.mustPress = swagNote.mustPress;
						sustainNote.gfNote = swagNote.gfNote;
						sustainNote.noteType = swagNote.noteType;
						sustainNote.vsliceParams = swagNote.vsliceParams;
						sustainNote.scrollFactor.set();
						sustainNote.parent = swagNote;
						unspawnNotes.push(sustainNote);
						swagNote.tail.push(sustainNote);

						sustainNote.correctionOffset = swagNote.height / 2;
						if(!PlayState.isPixelStage)
						{
							if(oldNote.isSustainNote)
							{
								oldNote.scale.y *= Note.SUSTAIN_SIZE / oldNote.frameHeight;
								oldNote.scale.y /= playbackRate;
								oldNote.resizeByRatio(curStepCrochet / Conductor.stepCrochet);
							}

							if(ClientPrefs.data.downScroll)
								sustainNote.correctionOffset = 0;
						}
						else if(oldNote.isSustainNote)
						{
							oldNote.scale.y /= playbackRate;
							oldNote.resizeByRatio(curStepCrochet / Conductor.stepCrochet);
						}

						var sustainPos = backend.ArrowLayout.position(ClientPrefs.data.arrowLayout, sustainNote.mustPress ? 1 : 0, noteColumn,
							FlxG.initialWidth, FlxG.initialHeight, ClientPrefs.data.downScroll, ClientPrefs.data.middleScroll, totalColumns);
						sustainNote.x = sustainPos.x + sustainNote.offsetX;
					}
				}

				var notePos = backend.ArrowLayout.position(ClientPrefs.data.arrowLayout, swagNote.mustPress ? 1 : 0, noteColumn,
					FlxG.initialWidth, FlxG.initialHeight, ClientPrefs.data.downScroll, ClientPrefs.data.middleScroll, totalColumns);
				swagNote.x = notePos.x + swagNote.offsetX;
				if(!noteTypes.contains(swagNote.noteType))
					noteTypes.push(swagNote.noteType);

				oldNote = swagNote;
			}
		}
		if(ghostNotesCaught>0)
		{
			var kept:Array<Note> = [];
			for(note in unspawnNotes)
				if(replaced.exists(note)) note.destroy(); else kept.push(note);
			unspawnNotes=kept;
		}
		trace('["${SONG.song.toUpperCase()}" CHART INFO]: Ghost Notes Cleared: $ghostNotesCaught');
		}
		for (event in songData.events) //Event Notes
			for (i in 0...event[1].length)
				makeEvent(event, i);

		if(!chartStreaming) unspawnNotes.sort(sortByTime);
		generatedMusic = true;
	}

	// called only once per different event (Used for precaching)
	function eventPushed(event:EventNote) {
		eventPushedUnique(event);
		if(eventsPushed.contains(event.event)) {
			return;
		}

		stagesFunc(function(stage:BaseStage) stage.eventPushed(event));
		eventsPushed.push(event.event);
	}

	// called by every event with the same name
	function eventPushedUnique(event:EventNote) {
		switch(event.event) {
			case "Change Character":
				var charType:Int = 0;
				switch(event.value1.toLowerCase()) {
					case 'gf' | 'girlfriend':
						charType = 2;
					case 'dad' | 'opponent':
						charType = 1;
					default:
						var val1:Int = Std.parseInt(event.value1);
						if(Math.isNaN(val1)) val1 = 0;
						charType = val1;
				}

				var newCharacter:String = event.value2;
				addCharacterToList(newCharacter, charType);

			case 'Play Sound':
				Paths.sound(event.value1); //Precache sound
		}
		stagesFunc(function(stage:BaseStage) stage.eventPushedUnique(event));
	}

	function eventEarlyTrigger(event:EventNote):Float {
		var returnedValue:Null<Float> = callOnScripts('eventEarlyTrigger', [event.event, event.value1, event.value2, event.strumTime], true);
		if(returnedValue != null && returnedValue != 0) {
			return returnedValue;
		}

		switch(event.event) {
			case 'Kill Henchmen': //Better timing so that the kill sound matches the beat intended
				return 280; //Plays 280ms before the actual position
		}
		return 0;
	}

	public static function sortByTime(Obj1:Dynamic, Obj2:Dynamic):Int
		return FlxSort.byValues(FlxSort.ASCENDING, Obj1.strumTime, Obj2.strumTime);

	function makeEvent(event:Array<Dynamic>, i:Int)
	{
		var subEvent:EventNote = {
			strumTime: event[0] + ClientPrefs.data.noteOffset,
			event: event[1][i][0],
			value1: event[1][i][1],
			value2: event[1][i][2]
		};
		eventNotes.push(subEvent);
		eventPushed(subEvent);
		callOnScripts('onEventPushed', [subEvent.event, subEvent.value1 != null ? subEvent.value1 : '', subEvent.value2 != null ? subEvent.value2 : '', subEvent.strumTime]);
	}

	public var skipArrowStartTween:Bool = false; //for lua
	private function generateStaticArrows(player:Int):Void
	{
		
		for (i in 0...totalColumns)
		{
			// FlxG.log.add(i);
			var targetAlpha:Float = 1;
			if (player < 1)
			{
				if(!ClientPrefs.data.opponentStrums) targetAlpha = 0;
				else targetAlpha = backend.ArrowLayout.opponentAlpha(ClientPrefs.data.arrowLayout, ClientPrefs.data.middleScroll, true);
			}

			var position = backend.ArrowLayout.position(ClientPrefs.data.arrowLayout, player, i, FlxG.initialWidth, FlxG.initialHeight, ClientPrefs.data.downScroll, ClientPrefs.data.middleScroll, totalColumns);
			var babyArrow:StrumNote = new StrumNote(position.x, position.y, i, player);
			babyArrow.downScroll = ClientPrefs.data.downScroll;
			if (!isStoryMode && !skipArrowStartTween)
			{
				//babyArrow.y -= 10;
				babyArrow.alpha = 0;
				FlxTween.tween(babyArrow, {/*y: babyArrow.y + 10,*/ alpha: targetAlpha}, 1, {ease: FlxEase.circOut, startDelay: 0.5 + (0.2 * i)});
			}
			else babyArrow.alpha = targetAlpha;

			if (player == 1)
				playerStrums.add(babyArrow);
			else opponentStrums.add(babyArrow);

			strumLineNotes.add(babyArrow);
		}
	}

	override function openSubState(SubState:FlxSubState)
	{
		stagesFunc(function(stage:BaseStage) stage.openSubState(SubState));
		if (paused)
		{
			if(vsliceEvents != null) vsliceEvents.pause();
			if (FlxG.sound.music != null)
			{
				FlxG.sound.music.pause();
				vocals.pause();
				opponentVocals.pause();
			}
			FlxTimer.globalManager.forEach(function(tmr:FlxTimer) if(!tmr.finished) tmr.active = false);
			FlxTween.globalManager.forEach(function(twn:FlxTween) if(!twn.finished) twn.active = false);
		}

		super.openSubState(SubState);
	}

	public var canResync:Bool = true;
	override function closeSubState()
	{
		super.closeSubState();
		
		stagesFunc(function(stage:BaseStage) stage.closeSubState());
		if (paused)
		{
			if (FlxG.sound.music != null && !startingSong && canResync)
			{
				resyncVocals();
			}
			FlxTimer.globalManager.forEach(function(tmr:FlxTimer) if(!tmr.finished) tmr.active = true);
			FlxTween.globalManager.forEach(function(twn:FlxTween) if(!twn.finished) twn.active = true);

			paused = false;
			if(jasperTiming != backend.NoteHitStyle.isJasper())
			{
				jasperTiming = backend.NoteHitStyle.isJasper();
				for(rating in ratingsData) rating.hitWindow = new Rating(rating.name).hitWindow;
				Conductor.safeZoneOffset = backend.NoteHitStyle.windowMs() * playbackRate;
			}
			if(vsliceEvents != null) vsliceEvents.resume();
			callOnScripts('onResume');
			resetRPC(startTimer != null && startTimer.finished);
		}
	}

	#if DISCORD_ALLOWED
	override public function onFocus():Void
	{
		super.onFocus();
		if (!paused && health > 0)
		{
			resetRPC(Conductor.songPosition > 0.0);
		}
	}

	override public function onFocusLost():Void
	{
		super.onFocusLost();
		if (!paused && health > 0 && autoUpdateRPC)
		{
			DiscordClient.changePresence(detailsPausedText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter());
		}
	}
	#end

	// Updating Discord Rich Presence.
	public var autoUpdateRPC:Bool = true; //performance setting for custom RPC things
	function resetRPC(?showTime:Bool = false)
	{
		#if DISCORD_ALLOWED
		if(!autoUpdateRPC) return;

		if (showTime)
			DiscordClient.changePresence(detailsText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter(), true, songLength - Conductor.songPosition - ClientPrefs.data.noteOffset);
		else
			DiscordClient.changePresence(detailsText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter());
		#end
	}

	function resyncVocals():Void
	{
		if(offlineRendering) return;
		if(finishTimer != null) return;

		trace('resynced vocals at ' + Math.floor(Conductor.songPosition));

		FlxG.sound.music.play();
		#if FLX_PITCH FlxG.sound.music.pitch = playbackRate; #end
		Conductor.songPosition = FlxG.sound.music.time + Conductor.offset;

		syncVocal(0, FlxG.sound.music.time);
		syncVocal(1, FlxG.sound.music.time);
	}

	public var paused:Bool = false;
	public var canReset:Bool = true;
	var startedCountdown:Bool = false;
	var canPause:Bool = true;
	var freezeCamera:Bool = false;
	var allowDebugKeys:Bool = true;

	public function updateStageScene(elapsed:Float):Void {super.update(elapsed);}

	override public function update(elapsed:Float)
	{
		characterFloat.beforeUpdate();
		popupCooldown = Math.max(0, popupCooldown - elapsed);
		splashCooldown = Math.max(0, splashCooldown - elapsed);
		if(!startingSong && !paused && FlxG.sound.music != null && FlxG.sound.music.playing)
			for(side in 0...2) if(pendingVocalStart[side]) syncVocal(side, FlxG.sound.music.time);
		if(!inCutscene && !paused && !freezeCamera) {
			FlxG.camera.followLerp = 0.04 * cameraSpeed * playbackRate;
			var idleAnim:Bool = (boyfriend.getAnimationName().startsWith('idle') || boyfriend.getAnimationName().startsWith('danceLeft') || boyfriend.getAnimationName().startsWith('danceRight'));
			if(!startingSong && !endingSong && idleAnim) {
				boyfriendIdleTime += elapsed;
				if(boyfriendIdleTime >= 0.15) { // Kind of a mercy thing for making the achievement easier to get as it's apparently frustrating to some playerss
					boyfriendIdled = true;
				}
			} else {
				boyfriendIdleTime = 0;
			}
		}
		else FlxG.camera.followLerp = 0;
		callOnScripts('onUpdate', [elapsed]);
		if(offlineRendering)cpuControlled=true;

		super.update(elapsed);
		if(tutorialOpening != null) tutorialOpening.update(elapsed);
		if(extraChartCharacter != null && extraChartCharacter.isPlayer && extraChartCharacter.getAnimationName().startsWith('sing') && extraChartCharacter.holdTimer > Conductor.stepCrochet * 0.0011 * extraChartCharacter.singDuration / Math.max(0.01, playbackRate))
		{
			extraChartCharacter.dance();
			extraChartCharacter.holdTimer = 0;
		}
		if(['Kade', 'JS Engine', 'H-Slice+JS'].contains(ClientPrefs.data.hudStyle))
		{
			if(ClientPrefs.data.hudStyle != 'H-Slice+JS') updateKadeNps();
			updateScoreText();
		}

		setOnScripts('curDecStep', curDecStep);
		setOnScripts('curDecBeat', curDecBeat);

		if(botplayTxt != null && botplayTxt.visible) {
			botplaySine += 180 * elapsed;
			botplayTxt.alpha = 1 - Math.sin((Math.PI * botplaySine) / 180);
		}

		if (controls.PAUSE && startedCountdown && canPause)
		{
			var ret:Dynamic = callOnScripts('onPause', null, true);
			if(stayingAfterSong || ret != LuaUtils.Function_Stop) {
				openPauseMenu();
			}
		}
		if(stayingAfterSong)
		{
			updateFloatingCharacters(paused ? 0 : elapsed);
			callOnScripts('onUpdatePost', [elapsed]);
			return;
		}

		if(!endingSong && !inCutscene && allowDebugKeys)
		{
			if (controls.justPressed('debug_1'))
				openChartEditor();
			else if (controls.justPressed('debug_2'))
				openCharacterEditor();
		}

		if(healthBar.bounds.max != null)
		{
			var nextHealth = overhealState.update(health, !paused && !startingSong && !endingSong ? elapsed : 0, healthBar.bounds.max, ClientPrefs.data.overheal);
			if(nextHealth != health) health = nextHealth;
		}

		updateIconsScale(elapsed);
		updateIconsPosition();

		if (startedCountdown && !paused)
		{
			if(startingSong || offlineRendering)
				Conductor.songPosition += elapsed * 1000 * playbackRate;
			else
				// The audio device keeps running when rendering exceeds the frame budget.
				// Use its clock for note timing instead of accumulating clamped frame time.
				Conductor.songPosition = FlxG.sound.music.time + Conductor.offset;
		}

		if (startingSong)
		{
			if (startedCountdown && Conductor.songPosition >= Conductor.offset)
				startSong();
			else if(!startedCountdown)
				Conductor.songPosition = -Conductor.crochet * 5 + Conductor.offset;
		}
		else if (!paused && updateTime)
		{
			var curTime:Float = Math.max(0, Conductor.songPosition - ClientPrefs.data.noteOffset);
			songPercent = (curTime / songLength);

			var songCalc:Float = (songLength - curTime);
			if(ClientPrefs.data.timeBarType == 'Time Elapsed') songCalc = curTime;

			var secondsTotal:Int = Math.floor(songCalc / 1000);
			if(secondsTotal < 0) secondsTotal = 0;

			if(ClientPrefs.data.timeBarType != 'Song Name')
				timeTxt.text = FlxStringUtil.formatTime(secondsTotal, false);
		}

		if (camZooming)
		{
			FlxG.camera.zoom = FlxMath.lerp(defaultCamZoom, FlxG.camera.zoom, Math.exp(-elapsed * 3.125 * camZoomingDecay * playbackRate));
			camHUD.zoom = FlxMath.lerp(1, camHUD.zoom, Math.exp(-elapsed * 3.125 * camZoomingDecay * playbackRate));
		}

		FlxG.watch.addQuick("secShit", curSection);
		FlxG.watch.addQuick("beatShit", curBeat);
		FlxG.watch.addQuick("stepShit", curStep);

		// RESET = Quick Game Over Screen
		if (!ClientPrefs.data.noReset && controls.RESET && canReset && !inCutscene && startedCountdown && !endingSong)
		{
			health = 0;
			trace("RESET = True");
		}
		doDeathCheck();

		if(chartStreaming) spawnChartNotes();
		else if (unspawnNotes[0] != null)
		{
			var time:Float = spawnTime * playbackRate;
			if(songSpeed < 1) time /= songSpeed;
			if(unspawnNotes[0].multSpeed < 1) time /= unspawnNotes[0].multSpeed;

			var hasScripts = false;
			#if LUA_ALLOWED
			hasScripts = luaArray.length > 0;
			#end
			#if HSCRIPT_ALLOWED
			hasScripts = hasScripts || hscriptArray.length > 0;
			#end
			var count = 0;
			while (count < unspawnNotes.length && unspawnNotes[count].strumTime - Conductor.songPosition < time)
			{
				var note = unspawnNotes[count];
				notes.insert(0, note);
				note.spawned = true;
				if(hasScripts)
				{
					// Callbacks may inspect or edit the queue between individual spawns.
					callOnLuas('onSpawnNote', [luaNoteIndex(note), note.noteData, note.noteType, note.isSustainNote, note.strumTime]);
					callOnHScript('onSpawnNote', [note]);
					var index = unspawnNotes.indexOf(note);
					if(index >= 0) unspawnNotes.splice(index, 1);
				}
				else count++;
			}
			if(count > 0) unspawnNotes.splice(0, count);
		}

		if (generatedMusic)
		{
			if(!inCutscene)
			{
				if(!cpuControlled)
					keysCheck();
				else
					playerDance();

				if(notes.length > 0)
				{
					if(startedCountdown)
					{
						var fakeCrochet:Float = (60 / SONG.bpm) * 1000;
						var i:Int = 0;
						while(i < notes.length)
						{
							var daNote:Note = notes.members[i];
							if(daNote == null || !daNote.exists) { i++; continue; }

							var strumGroup:FlxTypedGroup<StrumNote> = playerStrums;
							if(!daNote.mustPress) strumGroup = opponentStrums;

							var strum:StrumNote = strumGroup.members[daNote.noteData];
							var scroll = vsliceEvents == null ? 1 : vsliceEvents.scrollMultiplier(daNote.mustPress);
							if(scroll != daNote.eventScrollSpeed) {daNote.resizeByRatio(scroll / daNote.eventScrollSpeed); daNote.eventScrollSpeed = scroll;}
							daNote.followStrumNote(strum, fakeCrochet, songSpeed * scroll / playbackRate);

							if(daNote.mustPress)
							{
								if(cpuControlled && !daNote.blockHit && daNote.strumTime <= Conductor.songPosition)
									goodNoteHit(daNote);
							}
							else if (daNote.wasGoodHit && !daNote.hitByOpponent && !daNote.ignoreNote)
								opponentNoteHit(daNote);

							// Hits can remove/destroy this note. Never invalidate it a second
							// time after a stall, or put the same sprite into its pool twice.
							if(!daNote.exists) {if(notes.members[i] == daNote) i++; continue;}

							if(daNote.isSustainNote && strum.sustainReduce) daNote.clipToStrumNote(strum);

							// Kill extremely late notes and cause misses
							if (Conductor.songPosition - daNote.strumTime > noteKillOffset / Math.max(0.01, scroll))
							{
								if (daNote.mustPress && !cpuControlled && !daNote.ignoreNote && !endingSong && (daNote.tooLate || !daNote.wasGoodHit))
									noteMiss(daNote);

								daNote.active = daNote.visible = false;
								invalidateNote(daNote);
							}
							if(notes.members[i] == daNote) i++;
						}
					}
					else
					{
						notes.forEachAlive(function(daNote:Note)
						{
							daNote.canBeHit = false;
							daNote.wasGoodHit = false;
						});
					}
				}
			}
			checkEventNote();
			if(vsliceEvents != null) vsliceEvents.update(elapsed);
		}

		#if debug
		if(!endingSong && !startingSong) {
			if (FlxG.keys.justPressed.ONE) {
				KillNotes();
				FlxG.sound.music.onComplete();
			}
			if(FlxG.keys.justPressed.TWO) { //Go 10 seconds into the future :O
				setSongTime(Conductor.songPosition + 10000);
				clearNotesBefore(Conductor.songPosition);
			}
		}
		#end

		setOnScripts('botPlay', cpuControlled);
		if(jasperHud != null) jasperHud.refresh(songScore, combo, songMisses, totalPlayed == 0 ? -1 : ratingPercent, health, healthBar.bounds.max);
		updateFloatingCharacters(paused ? 0 : elapsed);
		callOnScripts('onUpdatePost', [elapsed]);
	}

	override public function onResize(width:Int, height:Int):Void
	{
		super.onResize(width, height);
		if(camHUD == null) return;
		camHUD.setSize(FlxG.initialWidth, FlxG.initialHeight);
		if(Std.isOfType(camHUD, backend.ui.HudCamera)) (cast camHUD:backend.ui.HudCamera).refreshViewport(true);
		else camHUD.setPosition((FlxG.width - FlxG.initialWidth) / 2, (FlxG.height - FlxG.initialHeight) / 2);
	}

	// Health icon updaters
	public dynamic function updateIconsScale(elapsed:Float)
	{
		var style = IconBop.resolve(ClientPrefs.data.iconBopStyle, ClientPrefs.data.hudStyle);
		iconP1.updateBop(elapsed * playbackRate, style, ClientPrefs.data.iconBopStrength, jasperHud != null ? 0.6 : 1);
		iconP2.updateBop(elapsed * playbackRate, style, ClientPrefs.data.iconBopStrength, jasperHud != null ? 0.6 : 1);
	}

	public dynamic function updateIconsPosition()
	{
		if(jasperHud != null)
		{
			iconP1.setPosition(1018, jasperHud.panelY + 2); iconP2.setPosition(112, jasperHud.panelY + 2); return;
		}
		var iconOffset:Int = 26;
		iconP1.x = healthBar.barCenter + (150 * iconP1.scale.x - 150) / 2 - iconOffset;
		iconP2.x = healthBar.barCenter - (150 * iconP2.scale.x) / 2 - iconOffset * 2;
	}

	function applyHudStyle():Void
	{
		switch(ClientPrefs.data.hudStyle)
		{
			case 'Jasper':
				healthBar.visible = false; scoreTxt.visible = false;
				jasperHud = new backend.ui.JasperHud(ClientPrefs.data.downScroll);
				jasperHud.visible = !ClientPrefs.data.hideHud;
				uiGroup.insert(0, jasperHud);
				botplayTxt.y = ClientPrefs.data.downScroll ? 152 : jasperHud.panelY - 42;
				if(ClientPrefs.data.downScroll)
				{timeTxt.y = FlxG.initialHeight - 42; timeBar.y = timeTxt.y + timeTxt.height / 4;}
			case 'V-Slice':
				var healthY:Float = ClientPrefs.data.downScroll ? FlxG.initialHeight * 0.1 : FlxG.initialHeight * 0.9;
				vSliceHealthBarBG.visible = !ClientPrefs.data.hideHud;
				vSliceHealthBarBG.setPosition((FlxG.initialWidth - vSliceHealthBarBG.width) * 0.5, healthY);
				healthBar.setPosition(vSliceHealthBarBG.x + 4, vSliceHealthBarBG.y + 4);
				healthBar.setGraphicSize(Std.int(vSliceHealthBarBG.width - 8), Std.int(vSliceHealthBarBG.height - 8));
				healthBar.updateHitbox();
				iconP1.y = iconP2.y = healthBar.y + (healthBar.height - iconP1.height) * 0.5;
				scoreTxt.fieldWidth = ClientPrefs.data.threeDigitSeparator ? 280 : 184;
				scoreTxt.x = vSliceHealthBarBG.x + vSliceHealthBarBG.width - scoreTxt.fieldWidth - 6;
				scoreTxt.y = vSliceHealthBarBG.y + 30;
				scoreTxt.alignment = RIGHT;
				scoreTxt.size = 20;
			case 'Forever', 'FPS Plus':
				healthBar.y=ClientPrefs.data.downScroll?(ClientPrefs.data.hudStyle=='Forever'?64:FlxG.initialHeight*.1):FlxG.initialHeight*.875;
				iconP1.y=iconP2.y=healthBar.y-75;
				scoreTxt.setPosition(40,ClientPrefs.data.hudStyle=='FPS Plus'?FlxG.initialHeight-33:healthBar.y+40);
				scoreTxt.fieldWidth=FlxG.initialWidth-80;scoreTxt.size=16;scoreTxt.alignment=CENTER;scoreTxt.borderSize=1.5;
				if(ClientPrefs.data.hudStyle=='Forever')
				{
					var header=new FlxText(0,ClientPrefs.data.downScroll?FlxG.initialHeight-40:10,FlxG.initialWidth,'- '+SONG.song+' ['+Difficulty.getString(PlayState.storyDifficulty,false)+'] -',20);
					header.setFormat(Paths.font('vcr.ttf'),20,FlxColor.WHITE,CENTER,OUTLINE,FlxColor.BLACK);header.scrollFactor.set();header.cameras=[camHUD];header.visible=!ClientPrefs.data.hideHud;uiGroup.add(header);
				}
			case 'Kade':
				healthBar.y = ClientPrefs.data.downScroll ? 50 : FlxG.initialHeight * 0.9;
				iconP1.y = iconP2.y = healthBar.y - 75;
				scoreTxt.x = 0;
				scoreTxt.y = healthBar.y + 50;
				scoreTxt.fieldWidth = FlxG.initialWidth;
				scoreTxt.alignment = CENTER;
				scoreTxt.size = 16;
				kadeWatermark = new FlxText(4, healthBar.y + 50, FlxG.initialWidth - 8, '', 16);
				kadeWatermark.setFormat(Paths.font('vcr.ttf'), 16, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
				kadeWatermark.scrollFactor.set();
				kadeWatermark.visible = !ClientPrefs.data.hideHud;
				kadeWatermark.cameras = [camHUD];
				uiGroup.add(kadeWatermark);
				kadeJudgementCounter = new FlxText(20, 0, 220, '', 18);
				kadeJudgementCounter.setFormat(Paths.font('vcr.ttf'), 18, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
				kadeJudgementCounter.borderSize = 2;
				kadeJudgementCounter.scrollFactor.set();
				kadeJudgementCounter.y = (FlxG.initialHeight - kadeJudgementCounter.height) / 2;
				kadeJudgementCounter.visible = !ClientPrefs.data.hideHud;
				kadeJudgementCounter.cameras = [camHUD];
				uiGroup.add(kadeJudgementCounter);
			case 'H-Slice+JS', 'JS Engine':
				scoreTxt.font = Paths.font('hslice-vcr.ttf');
				scoreTxt.setPosition(0, healthBar.y + (ClientPrefs.data.hudStyle == 'JS Engine' ? 50 : 30));
				scoreTxt.fieldWidth = FlxG.initialWidth;
				scoreTxt.size = 20;
				scoreTxt.alignment = CENTER;
				scoreTxt.borderSize = ClientPrefs.data.hudStyle == 'H-Slice+JS' ? 1.25 : 1.5;
				timeTxt.font = Paths.font('hslice-vcr.ttf');
				timeTxt.size = ClientPrefs.data.hudStyle == 'JS Engine' ? 20 : 32;
				timeTxt.borderSize = ClientPrefs.data.hudStyle == 'JS Engine' ? 3 : 2;
			case 'Codename':
				var statsX:Float = 160;
				var statsWidth:Float = FlxG.initialWidth - 320;
				var statsY:Float = healthBar.y + 30;
				scoreTxt.visible = false;
				codenameScoreTxt = new FlxText(statsX, statsY, statsWidth, '', 16);
				codenameScoreTxt.setFormat(Paths.font('vcr.ttf'), 16, FlxColor.WHITE, RIGHT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
				codenameMissesTxt = new FlxText(statsX, statsY, statsWidth, '', 16);
				codenameMissesTxt.setFormat(Paths.font('vcr.ttf'), 16, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
				codenameAccuracyTxt = new FlxText(statsX, statsY, statsWidth, '', 16);
				codenameAccuracyTxt.setFormat(Paths.font('vcr.ttf'), 16, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
				for (counter in [codenameScoreTxt, codenameMissesTxt, codenameAccuracyTxt])
				{
					counter.scrollFactor.set();
					counter.visible = !ClientPrefs.data.hideHud;
					counter.cameras = [camHUD];
					uiGroup.add(counter);
				}
			case _:
				if(vSliceHealthBarBG != null) vSliceHealthBarBG.visible = false;
		}

		healthBar.x = (FlxG.initialWidth - healthBar.width) / 2;
		if(kadeWatermark != null)
		{
			kadeWatermark.y = ClientPrefs.data.downScroll ? FlxG.initialHeight * 0.9 + 45 : healthBar.y + 50;
			kadeWatermark.text = '${SONG.song} - ${Difficulty.getString(PlayState.storyDifficulty, false)}';
		}
		updateScoreText();
	}

	function refreshStyleHudStats(percent:String):Void
	{
		if(codenameScoreTxt != null)
		{
			codenameScoreTxt.text = 'Score: ${formatCounter(songScore)}';
			codenameMissesTxt.text = 'Misses: ${formatCounter(songMisses)}';
			var rank = backend.ui.AccuracyRank.codename(totalPlayed == 0 ? -1 : ratingPercent);
			codenameAccuracyTxt.text = 'Accuracy: $percent ['+rank.name+']';
			codenameAccuracyTxt.color = rank.color;
		}
		if(kadeJudgementCounter != null)
		{
			var sicks:Int = ratingsData.length > 0 ? ratingsData[0].hits : 0;
			var goods:Int = ratingsData.length > 1 ? ratingsData[1].hits : 0;
			var bads:Int = ratingsData.length > 2 ? ratingsData[2].hits : 0;
			var shits:Int = ratingsData.length > 3 ? ratingsData[3].hits : 0;
			kadeJudgementCounter.text = 'Sicks: ${formatCounter(sicks)}\nGoods: ${formatCounter(goods)}\nBads: ${formatCounter(bads)}\nShits: ${formatCounter(shits)}\nMisses: ${formatCounter(songMisses)}';
		}
	}

	function updateKadeNps():Void
	{
		var songTime:Float = Conductor.songPosition;
		// Dense groups commit at their last tap. Measure completed event time,
		// allowing a bounded display delay instead of dropping an unfinished
		// frame from the one-second window. Idle counters still decay normally.
		if(cpuControlled && SONG.jasperNoteRuns != null && kadeNpsWatermark >= 0)
			songTime = Math.min(songTime,Math.max(songTime-60,kadeNpsWatermark));
		var cutoff:Float = songTime - 1000;
		if(cpuControlled && SONG.jasperNoteRuns != null)
		{
			// Evaluate completed run boundaries as well as video frames. A narrow
			// one-second peak must not disappear between two displayed frames.
			while(nextDenseNpsBoundary < denseNpsBoundaries.length && denseNpsBoundaries[nextDenseNpsBoundary] <= kadeNpsWatermark)
			{
				var value = denseNpsAt(denseNpsBoundaries[nextDenseNpsBoundary++]);
				if(value > kadePeakNps) kadePeakNps = value;
			}
			kadeCurrentNps = denseNpsAt(songTime);
			if(kadeCurrentNps > kadePeakNps) kadePeakNps = kadeCurrentNps;
			kadeHitTimes = kadeHitTimes.filter(time -> time >= cutoff-1000);
			kadeBatchedHitTimes = kadeBatchedHitTimes.filter(hit -> hit.time >= cutoff-1000);
			return;
		}
		kadeHitTimes = kadeHitTimes.filter(function(hitTime:Float)
		{
			return hitTime >= cutoff && hitTime <= songTime + 20;
		});
		kadeBatchedHitTimes = kadeBatchedHitTimes.filter(hit -> hit.time >= cutoff && hit.time <= songTime + 20);
		kadeCurrentNps = kadeHitTimes.length;
		for(hit in kadeBatchedHitTimes)
		{
			if(hit.first == null || hit.count <= 1 || hit.time <= hit.first) kadeCurrentNps += hit.count;
			else
			{
				var interval = (hit.time-hit.first)/(hit.count-1);
				var expired = Math.ceil((cutoff-hit.first)/interval-1e-9);
				kadeCurrentNps += hit.count-Std.int(Math.max(0,Math.min(hit.count,expired)));
			}
		}
		if(kadeCurrentNps > kadePeakNps) kadePeakNps = kadeCurrentNps;
	}

	function denseNpsAt(time:Float):Int
	{
		var cutoff = time-1000;
		var count = 0;
		for(hit in kadeHitTimes) if(hit >= cutoff && hit <= time) count++;
		for(hit in kadeBatchedHitTimes)
		{
			if(hit.first == null || hit.count <= 1 || hit.time <= hit.first)
			{
				if(hit.time >= cutoff && hit.time <= time) count += hit.count;
			}
			else
			{
				var interval = (hit.time-hit.first)/(hit.count-1);
				var first = Math.max(0,Math.ceil((cutoff-hit.first)/interval-1e-9));
				var last = Math.min(hit.count-1,Math.floor((time-hit.first)/interval+1e-9));
				if(last >= first) count += Std.int(last-first+1);
			}
		}
		return count;
	}

	var iconsAnimations:Bool = true;
	function set_health(value:Float):Float // You can alter how icon animations work here
	{
		if(!Math.isFinite(value)) return health;
		var full:Float = healthBar == null || healthBar.bounds.max == null ? 2.0 : healthBar.bounds.max;
		if(ClientPrefs.data.overheal)
		{
			value = Math.min(value, full * 2);
			overhealState.changed(health, value, full);
		}
		value = FlxMath.roundDecimal(value, 5); //Fix Float imprecision
		if(!iconsAnimations || healthBar == null || !healthBar.enabled || healthBar.valueFunction == null)
		{
			health = value;
			return health;
		}

		// update health bar
		health = value;
		var newPercent:Null<Float> = FlxMath.remapToRange(FlxMath.bound(healthBar.valueFunction(), healthBar.bounds.min, healthBar.bounds.max), healthBar.bounds.min, healthBar.bounds.max, 0, 100);
		healthBar.percent = (newPercent != null ? newPercent : 0);

		var playerIcon = iconP1.animation.curAnim;
		var opponentIcon = iconP2.animation.curAnim;
		if(playerIcon != null)
			playerIcon.curFrame = healthBar.percent < 20 && playerIcon.numFrames > 1 ? 1 : healthBar.percent > 80 && playerIcon.numFrames > 2 ? 2 : 0;
		if(opponentIcon != null)
			opponentIcon.curFrame = healthBar.percent > 80 && opponentIcon.numFrames > 1 ? 1 : healthBar.percent < 20 && opponentIcon.numFrames > 2 ? 2 : 0;
		return health;
	}

	function openPauseMenu()
	{
		FlxG.camera.followLerp = 0;
		persistentUpdate = false;
		persistentDraw = true;
		paused = true;

		if(FlxG.sound.music != null) {
			FlxG.sound.music.pause();
			vocals.pause();
			opponentVocals.pause();
		}
		if(!cpuControlled)
		{
			for (note in playerStrums)
				if(note.animation.curAnim != null && note.animation.curAnim.name != 'static')
				{
					note.playAnim('static');
					note.resetAnim = 0;
				}
		}
		openSubState(new PauseSubState());

		#if DISCORD_ALLOWED
		if(autoUpdateRPC) DiscordClient.changePresence(detailsPausedText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter());
		#end
	}

	function openChartEditor()
	{
		canResync = false;
		FlxG.camera.followLerp = 0;
		persistentUpdate = false;
		chartingMode = true;
		paused = true;

		if(FlxG.sound.music != null)
			FlxG.sound.music.stop();
		if(vocals != null)
			vocals.pause();
		if(opponentVocals != null)
			opponentVocals.pause();

		#if DISCORD_ALLOWED
		DiscordClient.changePresence("Chart Editor", null, null, true);
		DiscordClient.resetClientID();
		#end

		MusicBeatState.switchState(new ChartingState());
	}

	function openCharacterEditor()
	{
		canResync = false;
		FlxG.camera.followLerp = 0;
		persistentUpdate = false;
		paused = true;

		if(FlxG.sound.music != null)
			FlxG.sound.music.stop();
		if(vocals != null)
			vocals.pause();
		if(opponentVocals != null)
			opponentVocals.pause();

		#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end
		MusicBeatState.switchState(new CharacterEditorState(SONG.player2));
	}

	public var isDead:Bool = false; //Don't mess with this on Lua!!!
	public var gameOverTimer:FlxTimer;
	function doDeathCheck(?skipHealthCheck:Bool = false) {
		if (((skipHealthCheck && instakillOnMiss) || health <= 0) && !practiceMode && !isDead && gameOverTimer == null)
		{
			var ret:Dynamic = callOnScripts('onGameOver', null, true);
			if(ret != LuaUtils.Function_Stop)
			{
				FlxG.animationTimeScale = 1;
				boyfriend.stunned = true;
				deathCounter++;

				if(tutorialOpening != null) {tutorialOpening.destroy();tutorialOpening=null;}
				if(psychDialogue != null) {psychDialogue.finishThing=null;remove(psychDialogue);psychDialogue.destroy();psychDialogue=null;}
				if(dialogueView != null) {dialogueView.restore();dialogueView=null;}
				paused = true;
				canResync = false;
				canPause = false;
				if(vsliceEvents != null) vsliceEvents.gameOver();
				#if VIDEOS_ALLOWED
				if(videoCutscene != null)
				{
					videoCutscene.destroy();
					videoCutscene = null;
				}
				#end

				persistentUpdate = false;
				persistentDraw = false;
				FlxTimer.globalManager.clear();
				FlxTween.globalManager.clear();
				FlxG.camera.setFilters([]);

				if(GameOverSubstate.deathDelay > 0)
				{
					gameOverTimer = new FlxTimer().start(GameOverSubstate.deathDelay, function(_)
					{
						vocals.stop();
						opponentVocals.stop();
						FlxG.sound.music.stop();
						openSubState(new GameOverSubstate(boyfriend));
						gameOverTimer = null;
					});
				}
				else
				{
					vocals.stop();
					opponentVocals.stop();
					FlxG.sound.music.stop();
					openSubState(new GameOverSubstate(boyfriend));
				}

				// MusicBeatState.switchState(new GameOverState(boyfriend.getScreenPosition().x, boyfriend.getScreenPosition().y));

				#if DISCORD_ALLOWED
				// Game Over doesn't get his its variable because it's only used here
				if(autoUpdateRPC) DiscordClient.changePresence("Game Over - " + detailsText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter());
				#end
				isDead = true;
				return true;
			}
		}
		return false;
	}

	public function checkEventNote() {
		while(eventNotes.length > 0) {
			var leStrumTime:Float = eventNotes[0].strumTime;
			if(Conductor.songPosition < leStrumTime) {
				return;
			}

			var value1:String = '';
			if(eventNotes[0].value1 != null)
				value1 = eventNotes[0].value1;

			var value2:String = '';
			if(eventNotes[0].value2 != null)
				value2 = eventNotes[0].value2;

			triggerEvent(eventNotes[0].event, value1, value2, leStrumTime);
			eventNotes.shift();
		}
	}

	public function triggerEvent(eventName:String, value1:String, value2:String, strumTime:Float) {
		var flValue1:Null<Float> = Std.parseFloat(value1);
		var flValue2:Null<Float> = Std.parseFloat(value2);
		if(Math.isNaN(flValue1)) flValue1 = null;
		if(Math.isNaN(flValue2)) flValue2 = null;

		switch(eventName) {
			case 'V-Slice Event':
				if(vsliceEvents != null) vsliceEvents.trigger(value1, value2, strumTime);
			case 'Hey!':
				var value:Int = 2;
				switch(value1.toLowerCase().trim()) {
					case 'bf' | 'boyfriend' | '0':
						value = 0;
					case 'gf' | 'girlfriend' | '1':
						value = 1;
				}

				if(flValue2 == null || flValue2 <= 0) flValue2 = 0.6;

				if(value != 0) {
					if(dad.curCharacter.startsWith('gf') && (vsliceStage == null || vsliceStage.vslice != true)) { //Tutorial GF is actually Dad! The GF is an imposter!! ding ding ding ding ding ding ding, dindinding, end my suffering
						dad.playAnim('cheer', true);
						dad.specialAnim = true;
						dad.heyTimer = flValue2;
					} else if (gf != null) {
						gf.playAnim('cheer', true);
						gf.specialAnim = true;
						gf.heyTimer = flValue2;
					}
				}
				if(value != 1) {
					boyfriend.playAnim('hey', true);
					boyfriend.specialAnim = true;
					boyfriend.heyTimer = flValue2;
				}

			case 'Set GF Speed':
				if(flValue1 == null || flValue1 < 1) flValue1 = 1;
				gfSpeed = Math.round(flValue1);

			case 'Add Camera Zoom':
				if(ClientPrefs.data.camZooms && FlxG.camera.zoom < 1.35) {
					if(flValue1 == null) flValue1 = 0.015;
					if(flValue2 == null) flValue2 = 0.03;

					FlxG.camera.zoom += flValue1;
					camHUD.zoom += flValue2;
				}

			case 'Play Animation':
				//trace('Anim to play: ' + value1);
				var char:Character = dad;
				switch(value2.toLowerCase().trim()) {
					case 'bf' | 'boyfriend':
						char = boyfriend;
					case 'gf' | 'girlfriend':
						char = gf;
					default:
						if(flValue2 == null) flValue2 = 0;
						switch(Math.round(flValue2)) {
							case 1: char = boyfriend;
							case 2: char = gf;
						}
				}

				if (char != null)
				{
					char.playAnim(value1, true);
					char.specialAnim = true;
				}

			case 'Camera Follow Pos':
				if(camFollow != null)
				{
					isCameraOnForcedPos = false;
					if(flValue1 != null || flValue2 != null)
					{
						isCameraOnForcedPos = true;
						if(flValue1 == null) flValue1 = 0;
						if(flValue2 == null) flValue2 = 0;
						camFollow.x = flValue1;
						camFollow.y = flValue2;
					}
				}

			case 'Alt Idle Animation':
				var char:Character = dad;
				switch(value1.toLowerCase().trim()) {
					case 'gf' | 'girlfriend':
						char = gf;
					case 'boyfriend' | 'bf':
						char = boyfriend;
					default:
						var val:Int = Std.parseInt(value1);
						if(Math.isNaN(val)) val = 0;

						switch(val) {
							case 1: char = boyfriend;
							case 2: char = gf;
						}
				}

				if (char != null)
				{
					char.idleSuffix = value2;
					char.recalculateDanceIdle();
				}

			case 'Screen Shake':
				var valuesArray:Array<String> = [value1, value2];
				var targetsArray:Array<FlxCamera> = [camGame, camHUD];
				for (i in 0...targetsArray.length) {
					var split:Array<String> = valuesArray[i].split(',');
					var duration:Float = 0;
					var intensity:Float = 0;
					if(split[0] != null) duration = Std.parseFloat(split[0].trim());
					if(split[1] != null) intensity = Std.parseFloat(split[1].trim());
					if(Math.isNaN(duration)) duration = 0;
					if(Math.isNaN(intensity)) intensity = 0;

					if(duration > 0 && intensity != 0) {
						targetsArray[i].shake(intensity, duration);
					}
				}


			case 'Change Character':
				var charType:Int = 0;
				switch(value1.toLowerCase().trim()) {
					case 'gf' | 'girlfriend':
						charType = 2;
					case 'dad' | 'opponent':
						charType = 1;
					default:
						charType = Std.parseInt(value1);
						if(Math.isNaN(charType)) charType = 0;
				}

				switch(charType) {
					case 0:
						if(boyfriend.curCharacter != value2) {
							if(!boyfriendMap.exists(value2)) {
								addCharacterToList(value2, charType);
							}

							var lastAlpha:Float = boyfriend.alpha;
							boyfriend.alpha = 0.00001;
							boyfriend = boyfriendMap.get(value2);
							boyfriend.alpha = lastAlpha;
							iconP1.changeIcon(boyfriend.healthIcon);
						}
						setOnScripts('boyfriendName', boyfriend.curCharacter);

					case 1:
						if(dad.curCharacter != value2) {
							if(!dadMap.exists(value2)) {
								addCharacterToList(value2, charType);
							}

							var wasGf:Bool = dad.curCharacter.startsWith('gf-') || dad.curCharacter == 'gf';
							var lastAlpha:Float = dad.alpha;
							dad.alpha = 0.00001;
							dad = dadMap.get(value2);
							if(!dad.curCharacter.startsWith('gf-') && dad.curCharacter != 'gf') {
								if(wasGf && gf != null) {
									gf.visible = true;
								}
							} else if(gf != null) {
								gf.visible = false;
							}
							dad.alpha = lastAlpha;
							iconP2.changeIcon(dad.healthIcon);
						}
						setOnScripts('dadName', dad.curCharacter);

					case 2:
						if(gf != null)
						{
							if(gf.curCharacter != value2)
							{
								if(!gfMap.exists(value2)) {
									addCharacterToList(value2, charType);
								}

								var lastAlpha:Float = gf.alpha;
								gf.alpha = 0.00001;
								gf = gfMap.get(value2);
								gf.alpha = lastAlpha;
							}
							setOnScripts('gfName', gf.curCharacter);
						}
				}
				reloadHealthBarColors();

			case 'Change Scroll Speed':
				if (songSpeedType != "constant")
				{
					if(flValue1 == null) flValue1 = 1;
					if(flValue2 == null) flValue2 = 0;

					var newValue:Float = SONG.speed * ClientPrefs.getGameplaySetting('scrollspeed') * flValue1;
					if(flValue2 <= 0)
						songSpeed = newValue;
					else
						songSpeedTween = FlxTween.tween(this, {songSpeed: newValue}, flValue2 / playbackRate, {ease: FlxEase.linear, onComplete:
							function (twn:FlxTween)
							{
								songSpeedTween = null;
							}
						});
				}

			case 'Set Property':
				try
				{
					var trueValue:Dynamic = value2.trim();
					if (trueValue == 'true' || trueValue == 'false') trueValue = trueValue == 'true';
					else if (flValue2 != null) trueValue = flValue2;
					else trueValue = value2;

					var split:Array<String> = value1.split('.');
					if(split.length > 1) {
						LuaUtils.setVarInArray(LuaUtils.getPropertyLoop(split), split[split.length-1], trueValue);
					} else {
						LuaUtils.setVarInArray(this, value1, trueValue);
					}
				}
				catch(e:Dynamic)
				{
					var len:Int = e.message.indexOf('\n') + 1;
					if(len <= 0) len = e.message.length;
					#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
					addTextToDebug('ERROR ("Set Property" Event) - ' + e.message.substr(0, len), FlxColor.RED);
					#else
					FlxG.log.warn('ERROR ("Set Property" Event) - ' + e.message.substr(0, len));
					#end
				}

			case 'Play Sound':
				if(flValue2 == null) flValue2 = 1;
				FlxG.sound.play(Paths.sound(value1), flValue2);
		}

		stagesFunc(function(stage:BaseStage) stage.eventCalled(eventName, value1, value2, flValue1, flValue2, strumTime));
		callOnScripts('onEvent', [eventName, value1, value2, strumTime]);
	}

	public function moveCameraSection(?sec:Null<Int>):Void {
		if(sec == null) sec = curSection;
		if(sec < 0) sec = 0;

		if(SONG.notes[sec] == null) return;

		if (gf != null && SONG.notes[sec].gfSection)
		{
			moveCameraToGirlfriend();
			callOnScripts('onMoveCamera', ['gf']);
			return;
		}

		var isDad:Bool = (SONG.notes[sec].mustHitSection != true);
		moveCamera(isDad);
		if (isDad)
			callOnScripts('onMoveCamera', ['dad']);
		else
			callOnScripts('onMoveCamera', ['boyfriend']);
	}
	
	public function moveCameraToGirlfriend()
	{
		if(battlefieldTerrain != null) { followBattlefieldSinger(gf, girlfriendCameraOffset); return; }
		if(vsliceStage != null && vsliceStage.vslice == true)
		{
			camFollow.setPosition(backend.vslice.CharacterPlacement.focusX(gf, girlfriendCameraOffset), backend.vslice.CharacterPlacement.focusY(gf, girlfriendCameraOffset));
			return;
		}
		camFollow.setPosition(gf.getMidpoint().x, gf.getMidpoint().y);
		camFollow.x += gf.cameraPosition[0] + girlfriendCameraOffset[0];
		camFollow.y += gf.cameraPosition[1] + girlfriendCameraOffset[1];
		tweenCamIn();
	}

	// Follow the singer's grounded position, independent of animation frame bounds.
	function followBattlefieldSinger(actor:Character, cameraOffset:Array<Float>):Void
	{
		if(actor == null) return;
		var ratio = objects.BattlefieldTerrain.depthScale(actor.battlefieldDepth);
		var anchor = actor.x - actor.positionArray[0];
		var projected = objects.BattlefieldTerrain.CENTER_X + (anchor - objects.BattlefieldTerrain.CENTER_X) * ratio;
		camFollow.setPosition(640 + FlxMath.bound((projected - 640) * 0.42, -210, 210) + cameraOffset[0],
			360 + cameraOffset[1]);
	}

	var cameraTwn:FlxTween;
	public function moveCamera(isDad:Bool)
	{
		if(battlefieldTerrain != null)
		{
			followBattlefieldSinger(isDad ? dad : boyfriend, isDad ? opponentCameraOffset : boyfriendCameraOffset);
			return;
		}
		if(vsliceStage != null && vsliceStage.vslice == true)
		{
			var char = isDad ? dad : boyfriend;
			var offset = isDad ? opponentCameraOffset : boyfriendCameraOffset;
			if(char != null) camFollow.setPosition(backend.vslice.CharacterPlacement.focusX(char, offset), backend.vslice.CharacterPlacement.focusY(char, offset));
			return;
		}
		if(isDad)
		{
			if(dad == null) return;
			camFollow.setPosition(dad.getMidpoint().x + 150, dad.getMidpoint().y - 100);
			camFollow.x += dad.cameraPosition[0] + opponentCameraOffset[0];
			camFollow.y += dad.cameraPosition[1] + opponentCameraOffset[1];
			tweenCamIn();
		}
		else
		{
			if(boyfriend == null) return;
			camFollow.setPosition(boyfriend.getMidpoint().x - 100, boyfriend.getMidpoint().y - 100);
			camFollow.x -= boyfriend.cameraPosition[0] - boyfriendCameraOffset[0];
			camFollow.y += boyfriend.cameraPosition[1] + boyfriendCameraOffset[1];

			if (songName == 'tutorial' && cameraTwn == null && FlxG.camera.zoom != 1)
			{
				cameraTwn = FlxTween.tween(FlxG.camera, {zoom: 1}, (Conductor.stepCrochet * 4 / 1000), {ease: FlxEase.elasticInOut, onComplete:
					function (twn:FlxTween)
					{
						cameraTwn = null;
					}
				});
			}
		}
	}

	public function tweenCamIn() {
		if (songName == 'tutorial' && cameraTwn == null && FlxG.camera.zoom != 1.3) {
			cameraTwn = FlxTween.tween(FlxG.camera, {zoom: 1.3}, (Conductor.stepCrochet * 4 / 1000), {ease: FlxEase.elasticInOut, onComplete:
				function (twn:FlxTween) {
					cameraTwn = null;
				}
			});
		}
	}

	public function finishSong(?ignoreNoteOffset:Bool = false):Void
	{
		if(stayingAfterSong) return;
		updateTime = false;
		FlxG.sound.music.volume = 0;

		vocals.volume = 0;
		vocals.pause();
		opponentVocals.volume = 0;
		opponentVocals.pause();

		if(ClientPrefs.data.noteOffset <= 0 || ignoreNoteOffset) {
			endCallback();
		} else {
			finishTimer = new FlxTimer().start(ClientPrefs.data.noteOffset / 1000, function(tmr:FlxTimer) {
				endCallback();
			});
		}
	}



	function clearChartPool():Void
	{
		for(pool in chartNotePool) for(note in pool) note.destroy();
		chartNotePool=[];
	}

	inline function luaNoteIndex(note:Note):Int
	{
		#if LUA_ALLOWED
		return luaArray.length > 0 ? notes.members.indexOf(note) : -1;
		#else
		return -1;
		#end
	}

	function chartNoteCallbacks():Bool
	{
		var names = ['onSpawnNote','goodNoteHitPre','goodNoteHit','opponentNoteHitPre','opponentNoteHit','noteMiss'];
		#if LUA_ALLOWED
		for(lua in luaArray) if(lua != null)
		{
			for(name in names) if(lua.hasFunction(name)) return true;
			#if HSCRIPT_ALLOWED
			if(lua.hscript != null) for(name in names) if(lua.hscript.exists(name)) return true;
			#end
		}
		#end
		#if HSCRIPT_ALLOWED
		for(script in hscriptArray) if(script != null) for(name in names) if(script.exists(name)) return true;
		#end
		return false;
	}

	function spawnChartNotes():Void
	{
		var spawned = 0;
		var denseChart = SONG.jasperDenseBotplay == true;
		chartPoolEnabled = curStage == 'stage' || denseChart && !chartNoteCallbacks();
		#if LUA_ALLOWED
		chartPoolEnabled = chartPoolEnabled && (luaArray.length == 0 || denseChart);
		#end
		#if HSCRIPT_ALLOWED
		chartPoolEnabled = chartPoolEnabled && (hscriptArray.length == 0 || denseChart);
		#end
		var skin = stageUI + '|' + Mods.currentModDirectory + '|' + SONG.arrowSkin + '|' + ClientPrefs.data.noteSkin + '|' + totalColumns;
		if(skin != chartPoolSkin) {clearChartPool();chartPoolSkin=skin;}
		var living = Math.max(0,notes.countLiving());
		var batching = cpuControlled && ClientPrefs.data.batchDenseBotplay && (curStage == 'stage' || denseChart) && !chartNoteCallbacks();
		var frameWindow = 1000 * Math.max(1.0 / Math.max(1,FlxG.drawFramerate), Math.min(0.05,FlxG.elapsed));
		while(nextChartNote < unspawnNotes.length && spawned < backend.LargeChart.SPAWNS_PER_FRAME && living < backend.LargeChart.MAX_ACTIVE)
		{
			var data:backend.ChartNote = unspawnNotes[nextChartNote];
			if(data == null || data.discarded) {nextChartNote++;continue;}
			var lead = spawnTime * playbackRate / Math.min(1,Math.max(0.01,songSpeed)) / Math.min(1,Math.max(0.01,data.multSpeed));
			if(denseChart) lead = Math.min(lead,(FlxG.initialHeight+200)/(.45*Math.max(.01,songSpeed*data.multSpeed))*playbackRate);
			if(data.strumTime-Conductor.songPosition >= lead) break;
			nextChartNote++;
			var pool = data.noteData < chartNotePool.length ? chartNotePool[data.noteData] : null;
			var poolEligible = chartPoolEnabled && data.canBatch();
			var note = data.materialize(this,poolEligible && pool != null && pool.length > 0 ? pool.pop() : null);
			note.chartPoolEligible = poolEligible;
			if(batching && data.canBatch())
			{
				// Interleaved lanes keep their own batch. Never consume a different lane/type.
				var scan = nextChartNote;
				while(scan < unspawnNotes.length)
				{
					var candidate:backend.ChartNote = unspawnNotes[scan];
					if(candidate == null) {scan++;continue;}
					if(candidate.strumTime-data.strumTime >= frameWindow) break;
					if(!candidate.discarded && data.matchesBatch(candidate))
					{
						if(note.chartBatch == null) note.chartBatch = [data];
						note.chartBatch.push(candidate);note.chartDensity += candidate.density;
						note.strumTime = Math.max(note.strumTime,candidate.strumTime);
						candidate.discarded=true;
					}
					scan++;
				}
			}
			notes.add(note);note.spawned=true;spawned++;living++;
			#if LUA_ALLOWED
			if(luaArray.length > 0) callOnLuas('onSpawnNote',[luaNoteIndex(note),note.noteData,note.noteType,note.isSustainNote,note.strumTime]);
			#end
			#if HSCRIPT_ALLOWED
			if(hscriptArray.length > 0) callOnHScript('onSpawnNote',[note]);
			#end
		}
	}

	public var transitioning = false;
	function usesFreeplayChangers():Bool
		return !isStoryMode && !chartingMode && !chartTestMode && !offlineRendering && !stageFreeplayMode;

	public function cameraBeatZoomEnabled():Bool
		return ClientPrefs.data.camZooms && (!usesFreeplayChangers() || ClientPrefs.getGameplaySetting('freeplayCameraBeatZoom') != false);

	function holdCompletedSong():Void
	{
		stayingAfterSong = true;
		canPause = true;
		canResync = false;
		Conductor.songPosition = songLength + Conductor.offset;
		if(FlxG.sound.music != null)
		{
			FlxG.sound.music.onComplete = null;
			FlxG.sound.music.stop();
		}
		if(vocals != null) vocals.stop();
		if(opponentVocals != null) opponentVocals.stop();
		KillNotes();
		clearChartPool();
		for(receptor in strumLineNotes)
		{
			receptor.playAnim('static', true);
			receptor.resetAnim = 0;
		}
		botplayTxt.visible = false;

		var message = new FlxText(0, 14, FlxG.initialWidth,
			Language.getPhrase('song_complete_pause', 'Song complete   |   Pause to restart or exit'), 20);
		message.setFormat(Paths.font('vcr.ttf'), 20, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
		message.scrollFactor.set();
		message.cameras = [camHUD];
		add(message);
	}

	public function endSong()
	{
		if(stayingAfterSong) return true;
		//Should kill you if you tried to cheat
		if(!startingSong)
		{
			notes.forEachAlive(function(daNote:Note)
			{
				if(daNote.strumTime < songLength - Conductor.safeZoneOffset)
					health -= 0.05 * healthLoss;
			});
			for (i in (chartStreaming ? nextChartNote : 0)...unspawnNotes.length)
			{
				var daNote = unspawnNotes[i];
				if(daNote != null && daNote.strumTime < songLength - Conductor.safeZoneOffset)
					health -= 0.05 * healthLoss;
			}

			if(doDeathCheck()) {
				return false;
			}
		}

		timeBar.visible = false;
		timeTxt.visible = false;
		canPause = false;
		endingSong = true;
		camZooming = false;
		inCutscene = false;
		updateTime = false;

		deathCounter = 0;
		seenCutscene = false;

		#if ACHIEVEMENTS_ALLOWED
		var weekNoMiss:String = WeekData.getWeekFileName() + '_nomiss';
		checkForAchievement([weekNoMiss, 'ur_bad', 'ur_good', 'hype', 'two_keys', 'toastie' #if BASE_GAME_FILES, 'debugger' #end]);
		#end

		var ret:Dynamic = callOnScripts('onEndSong', null, true);
		if(ret != LuaUtils.Function_Stop && !transitioning)
		{
			if(chartTestMode || offlineRendering)
			{
				returnToChartTest();
				return true;
			}
			#if !switch
			var percent:Float = ratingPercent;
			if(Math.isNaN(percent)) percent = 0;
			Highscore.saveScore(Song.loadedSongName, songScore, storyDifficulty, percent);
			#end
			if(usesFreeplayChangers() && ClientPrefs.getGameplaySetting('stayAfterSong') == true)
			{
				holdCompletedSong();
				return true;
			}
			playbackRate = 1;

			if (chartingMode)
			{
				openChartEditor();
				return false;
			}

			if (isStoryMode)
			{
				campaignScore += songScore;
				campaignMisses += songMisses;

				storyPlaylist.remove(storyPlaylist[0]);

				if (storyPlaylist.length <= 0)
				{
					Mods.loadTopMod();
					FlxG.sound.playMusic(Paths.music('freakyMenu'));
					#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end

					canResync = false;
					MusicBeatState.switchState(new StoryMenuState());

					// if ()
					if(!ClientPrefs.getGameplaySetting('practice') && !ClientPrefs.getGameplaySetting('botplay')) {
						StoryMenuState.weekCompleted.set(WeekData.weeksList[storyWeek], true);
						Highscore.saveWeekScore(WeekData.getWeekFileName(), campaignScore, storyDifficulty);

						FlxG.save.data.weekCompleted = StoryMenuState.weekCompleted;
						FlxG.save.flush();
					}
					changedDifficulty = false;
				}
				else
				{
					var difficulty:String = Difficulty.getFilePath();

					trace('LOADING NEXT SONG');
					trace(Paths.formatToSongPath(PlayState.storyPlaylist[0]) + difficulty);

					FlxTransitionableState.skipNextTransIn = true;
					FlxTransitionableState.skipNextTransOut = true;
					prevCamFollow = camFollow;

					Song.loadFromJson(PlayState.storyPlaylist[0] + difficulty, PlayState.storyPlaylist[0]);
					FlxG.sound.music.stop();

					canResync = false;
					LoadingState.prepareToSong();
					LoadingState.loadAndSwitchState(new PlayState(), false, false);
				}
			}
			else
			{
				trace('WENT BACK TO FREEPLAY??');
				Mods.loadTopMod();
				#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end

				canResync = false;
				MusicBeatState.switchState(new FreeplayState());
				FlxG.sound.playMusic(Paths.music('freakyMenu'));
				changedDifficulty = false;
			}
			transitioning = true;
		}
		return true;
	}

	public function returnToChartTest():Void
	{
		canResync = false;
		transitioning = true;
		playbackRate = 1;
		startOnTime = 0;
		chartingMode = false;
		seenCutscene = false;
		deathCounter = 0;
		MusicBeatState.switchState(new states.editors.ChartRenderState(true));
		FlxG.sound.playMusic(Paths.music('freakyMenu'));
	}

	public function KillNotes() {
		while(notes.length > 0) {
			var daNote:Note = notes.members[0];
			daNote.active = false;
			daNote.visible = false;
			invalidateNote(daNote);
		}
		unspawnNotes = [];
		nextChartNote = 0;
		eventNotes = [];
	}

	public var totalPlayed:Int = 0;
	public var totalNotesHit:Float = 0.0;

	public var showCombo:Bool = false;
	public var showComboNum:Bool = true;
	public var showRating:Bool = true;

	// Stores Ratings and Combo Sprites in a group
	public var comboGroup:FlxSpriteGroup;
	// Stores HUD Objects in a Group
	public var uiGroup:FlxSpriteGroup;
	// Stores Note Objects in a Group
	public var noteGroup:FlxTypedGroup<FlxBasic>;

	inline function formatCounter(value:Int):String
		return backend.NumberFormat.group(Std.string(value), ClientPrefs.data.threeDigitSeparator);

	var comboDigits = new objects.ComboDigits();
	var popupCooldown:Float = 0;
	var splashCooldown:Float = 0;

	function allowScorePopup():Bool
	{
		if(!ClientPrefs.data.scorePopups || ClientPrefs.data.hideHud || popupCooldown > 0) return false;
		popupCooldown = Math.max(backend.PerformanceSettings.popupInterval(),chartStreaming ? 1.0/60 : 0);
		return true;
	}

	function removePopup(sprite:FlxSprite):Void
	{
		if(sprite == null) return;
		FlxTween.cancelTweensOf(sprite);
		comboGroup.remove(sprite);
		sprite.destroy();
	}

	private function cachePopUpScore()
	{
		if(!ClientPrefs.data.scorePopups || ClientPrefs.data.hideHud) return;
		var uiFolder:String = "";
		if (stageUI != "normal")
			uiFolder = uiPrefix + "UI/";

		for (rating in ratingsData)
			Paths.image(uiFolder + rating.image + uiPostfix);
		for (i in 0...10)
			Paths.image(uiFolder + 'num' + i + uiPostfix);
	}

	private function popUpScore(note:Note = null):Void
	{
		var noteDiff:Float = cpuControlled ? 0 : Math.abs(note.strumTime - Conductor.songPosition + ClientPrefs.data.ratingOffset);
		vocals.volume = 1;

		var score:Int = 350;

		//tryna do MS based judgment due to popular demand
		var daRating:Rating = Conductor.judgeNote(ratingsData, noteDiff / playbackRate);

		totalNotesHit += daRating.ratingMod * note.chartDensity;
		note.ratingMod = daRating.ratingMod;
		if(!note.ratingDisabled) daRating.hits += note.chartDensity;
		note.rating = daRating.name;
		score = daRating.score;

		if(daRating.noteSplash && !note.noteSplashData.disabled)
			spawnNoteSplashOnNote(note);

		if(!cpuControlled) {
			songScore += score * note.chartDensity;
			if(!note.ratingDisabled)
			{
				songHits += note.chartDensity;
				totalPlayed += note.chartDensity;
				RecalculateRating(false);
			}
		}

		if(!allowScorePopup()) return;

		if (!ClientPrefs.data.comboStacking && comboGroup.members.length > 0)
		{
			for (spr in comboGroup)
			{
				if(spr == null) continue;

				removePopup(spr);
			}
		}

		var placement:Float = FlxG.initialWidth * 0.35;
		var rating:FlxSprite = new FlxSprite();
		var uiFolder:String = "";
		var antialias:Bool = ClientPrefs.data.antialiasing;
		if (stageUI != "normal")
		{
			uiFolder = uiPrefix + "UI/";
			antialias = !isPixelStage;
		}

		rating.loadGraphic(Paths.image(uiFolder + daRating.image + uiPostfix));
		rating.setPosition((FlxG.initialWidth - rating.width) / 2, (FlxG.initialHeight - rating.height) / 2);
		rating.x = placement - 40;
		rating.y -= 60;
		rating.acceleration.y = 550 * playbackRate * playbackRate;
		rating.velocity.y -= FlxG.random.int(140, 175) * playbackRate;
		rating.velocity.x -= FlxG.random.int(0, 10) * playbackRate;
		rating.visible = (!ClientPrefs.data.hideHud && showRating);
		rating.x += ClientPrefs.data.comboOffset[0];
		rating.y -= ClientPrefs.data.comboOffset[1];
		rating.antialiasing = antialias;

		comboGroup.add(rating);

		if(!PlayState.isPixelStage) rating.setGraphicSize(Std.int(rating.width * 0.7));
		else rating.setGraphicSize(Std.int(rating.width * daPixelZoom * 0.85));
		rating.updateHitbox();
		if(ClientPrefs.data.comboNotesOverall)
		{
			popUpNoteCounter(false);
			FlxTween.tween(rating, {alpha: 0}, 0.2 / playbackRate, {
				startDelay: Conductor.crochet * 0.001 / playbackRate,
				onComplete: function(tween:FlxTween) removePopup(rating)
			});
			return;
		}

		var comboSpr:FlxSprite = new FlxSprite().loadGraphic(Paths.image(uiFolder + 'combo' + uiPostfix));
		comboSpr.setPosition((FlxG.initialWidth - comboSpr.width) / 2, (FlxG.initialHeight - comboSpr.height) / 2);
		comboSpr.x = placement;
		comboSpr.acceleration.y = FlxG.random.int(200, 300) * playbackRate * playbackRate;
		comboSpr.velocity.y -= FlxG.random.int(140, 160) * playbackRate;
		comboSpr.visible = (!ClientPrefs.data.hideHud && showCombo);
		comboSpr.x += ClientPrefs.data.comboOffset[0];
		comboSpr.y -= ClientPrefs.data.comboOffset[1];
		comboSpr.antialiasing = antialias;
		comboSpr.y += 60;
		comboSpr.velocity.x += FlxG.random.int(1, 10) * playbackRate;
		if(!PlayState.isPixelStage) comboSpr.setGraphicSize(Std.int(comboSpr.width * 0.7));
		else comboSpr.setGraphicSize(Std.int(comboSpr.width * daPixelZoom * 0.85));
		comboSpr.updateHitbox();
		var daLoop:Float = 0;
		var xThing:Float = 0;
		if (showCombo)
			comboGroup.add(comboSpr);

		var separatedScore = backend.NumberFormat.group(Std.string(combo).lpad('0', 3), ClientPrefs.data.threeDigitSeparator);
		for (i in 0...separatedScore.length)
		{
			var character = separatedScore.charAt(i);
			var numScore = comboDigits.makeGlyph(character, uiFolder);
			numScore.setPosition((FlxG.initialWidth - numScore.width) / 2, (FlxG.initialHeight - numScore.height) / 2);
			numScore.x = placement + daLoop - 90 + ClientPrefs.data.comboOffset[2];
			numScore.y += 80 - ClientPrefs.data.comboOffset[3];

			if (!PlayState.isPixelStage) numScore.setGraphicSize(Std.int(numScore.width * 0.5));
			else numScore.setGraphicSize(Std.int(numScore.width * daPixelZoom));
			numScore.updateHitbox();

			numScore.acceleration.y = FlxG.random.int(200, 300) * playbackRate * playbackRate;
			numScore.velocity.y -= FlxG.random.int(140, 160) * playbackRate;
			numScore.velocity.x = FlxG.random.float(-5, 5) * playbackRate;
			numScore.visible = !ClientPrefs.data.hideHud;
			numScore.antialiasing = antialias;

			//if (combo >= 10 || combo == 0)
			if(showComboNum)
				comboGroup.add(numScore);

			FlxTween.tween(numScore, {alpha: 0}, 0.2 / playbackRate, {
				onComplete: function(tween:FlxTween)
				{
					removePopup(numScore);
				},
				startDelay: Conductor.crochet * 0.002 / playbackRate
			});

			daLoop += character == ',' ? (isPixelStage ? 24 : 18) : 43;
			if(numScore.x > xThing) xThing = numScore.x;
		}
		comboSpr.x = xThing + 50;
		FlxTween.tween(rating, {alpha: 0}, 0.2 / playbackRate, {
			startDelay: Conductor.crochet * 0.001 / playbackRate
		});

		FlxTween.tween(comboSpr, {alpha: 0}, 0.2 / playbackRate, {
			onComplete: function(tween:FlxTween)
			{
				removePopup(comboSpr);
				removePopup(rating);
			},
			startDelay: Conductor.crochet * 0.002 / playbackRate
		});
	}

	function popUpNoteCounter(clearExisting:Bool = true):Void
	{
		if(clearExisting && !allowScorePopup()) return;
		if(clearExisting && !ClientPrefs.data.comboStacking && comboGroup.members.length > 0)
		{
			for(spr in comboGroup)
			{
				if(spr == null) continue;
				removePopup(spr);
			}
		}

		if(ClientPrefs.data.hideHud || !showComboNum) return;
		var uiFolder:String = stageUI != 'normal' ? uiPrefix + 'UI/' : '';
		var antialias:Bool = ClientPrefs.data.antialiasing && !isPixelStage;
		var digits = backend.NumberFormat.group(Std.string(combo).lpad('0', 3), ClientPrefs.data.threeDigitSeparator);
		var placement:Float = FlxG.initialWidth * 0.35;
		var daLoop:Float = 0;
		for(i in 0...digits.length)
		{
			var character = digits.charAt(i);
			var numScore = comboDigits.makeGlyph(character, uiFolder);
			numScore.setPosition((FlxG.initialWidth - numScore.width) / 2, (FlxG.initialHeight - numScore.height) / 2);
			numScore.x = placement + daLoop - 90 + ClientPrefs.data.comboOffset[2];
			numScore.y += 80 - ClientPrefs.data.comboOffset[3];
			if(!isPixelStage) numScore.setGraphicSize(Std.int(numScore.width * 0.5));
			else numScore.setGraphicSize(Std.int(numScore.width * daPixelZoom));
			numScore.updateHitbox();
			numScore.acceleration.y = FlxG.random.int(200, 300) * playbackRate * playbackRate;
			numScore.velocity.y -= FlxG.random.int(140, 160) * playbackRate;
			numScore.velocity.x = FlxG.random.float(-5, 5) * playbackRate;
			numScore.visible = true;
			numScore.antialiasing = antialias;
			comboGroup.add(numScore);
			FlxTween.tween(numScore, {alpha: 0}, 0.2 / playbackRate, {
				onComplete: function(tween:FlxTween) removePopup(numScore),
				startDelay: Conductor.crochet * 0.002 / playbackRate
			});
			daLoop += character == ',' ? (isPixelStage ? 24 : 18) : 43;
		}
	}

	public var strumsBlocked:Array<Bool> = [];
	private function onKeyPress(event:KeyboardEvent):Void
	{

		var eventKey:FlxKey = event.keyCode;
		var key:Int = getKeyFromEvent(keysArray, eventKey);

		if (!controls.controllerMode)
		{
			#if debug
			//Prevents crash specifically on debug without needing to try catch shit
			@:privateAccess if (!FlxG.keys._keyListMap.exists(eventKey)) return;
			#end

			if(FlxG.keys.checkStatus(eventKey, JUST_PRESSED)) keyPressed(key);
		}
	}

	private function keyPressed(key:Int)
	{
		if(cpuControlled || paused || inCutscene || key < 0 || key >= playerStrums.length || !generatedMusic || endingSong || boyfriend.stunned) return;

		var ret:Dynamic = callOnScripts('onKeyPressPre', [key]);
		if(ret == LuaUtils.Function_Stop) return;

		// more accurate hit time for the ratings?
		var lastTime:Float = Conductor.songPosition;
		if(Conductor.songPosition >= 0) Conductor.songPosition = FlxG.sound.music.time + Conductor.offset;

		// obtain notes that the player can hit
		var plrInputNotes:Array<Note> = notes.members.filter(function(n:Note):Bool {
			var canHit:Bool = n != null && !strumsBlocked[n.noteData] && n.canBeHit && n.mustPress && !n.tooLate && !n.wasGoodHit && !n.blockHit;
			return canHit && !n.isSustainNote && n.noteData == key;
		});
		plrInputNotes.sort(sortHitNotes);

		if (plrInputNotes.length != 0) { // slightly faster than doing `> 0` lol
			var funnyNote:Note = plrInputNotes[0]; // front note

			if (plrInputNotes.length > 1) {
				var doubleNote:Note = plrInputNotes[1];

				if (doubleNote.noteData == funnyNote.noteData) {
					// if the note has a 0ms distance (is on top of the current note), kill it
					if (Math.abs(doubleNote.strumTime - funnyNote.strumTime) < 1.0)
						invalidateNote(doubleNote);
					else if (doubleNote.strumTime < funnyNote.strumTime)
					{
						// replace the note if its ahead of time (or at least ensure "doubleNote" is ahead)
						funnyNote = doubleNote;
					}
				}
			}
			goodNoteHit(funnyNote);
		}
		else
		{
			if (ClientPrefs.data.ghostTapping)
				callOnScripts('onGhostTap', [key]);
			else
				noteMissPress(key);
		}

		// Needed for the  "Just the Two of Us" achievement.
		//									- Shadow Mario
		if(!keysPressed.contains(key)) keysPressed.push(key);

		//more accurate hit time for the ratings? part 2 (Now that the calculations are done, go back to the time it was before for not causing a note stutter)
		Conductor.songPosition = lastTime;

		var spr:StrumNote = playerStrums.members[key];
		if(strumsBlocked[key] != true && spr != null && spr.animation.curAnim.name != 'confirm')
		{
			spr.playAnim('pressed');
			spr.resetAnim = 0;
		}
		callOnScripts('onKeyPress', [key]);
	}

	public static function sortHitNotes(a:Note, b:Note):Int
	{
		if (a.lowPriority && !b.lowPriority)
			return 1;
		else if (!a.lowPriority && b.lowPriority)
			return -1;

		return FlxSort.byValues(FlxSort.ASCENDING, a.strumTime, b.strumTime);
	}

	private function onKeyRelease(event:KeyboardEvent):Void
	{
		var eventKey:FlxKey = event.keyCode;
		var key:Int = getKeyFromEvent(keysArray, eventKey);
		if(!controls.controllerMode && key > -1 && !FlxG.keys.anyPressed(controls.keyboardBinds[keysArray[key]])) keyReleased(key);
	}

	private function keyReleased(key:Int)
	{
		if(cpuControlled || !startedCountdown || paused || key < 0 || key >= playerStrums.length) return;

		var ret:Dynamic = callOnScripts('onKeyReleasePre', [key]);
		if(ret == LuaUtils.Function_Stop) return;

		var spr:StrumNote = playerStrums.members[key];
		if(spr != null)
		{
			spr.playAnim('static');
			spr.resetAnim = 0;
		}
		callOnScripts('onKeyRelease', [key]);
	}

	public static function getKeyFromEvent(arr:Array<String>, key:FlxKey):Int
	{
		if(key != NONE)
		{
			for (i in 0...arr.length)
			{
				var note:Array<FlxKey> = Controls.instance.keyboardBinds[arr[i]];
				for (noteKey in note)
					if(key == noteKey)
						return i;
			}
		}
		return -1;
	}

	// Hold notes
	private function keysCheck():Void
	{
		// HOLDING
		var holdArray:Array<Bool> = [];
		var pressArray:Array<Bool> = [];
		var releaseArray:Array<Bool> = [];
		for (key in keysArray)
		{
			holdArray.push(controls.pressed(key));
			pressArray.push(controls.justPressed(key));
			releaseArray.push(controls.justReleased(key));
		}

		// TO DO: Find a better way to handle controller inputs, this should work for now
		if(controls.controllerMode && pressArray.contains(true))
			for (i in 0...pressArray.length)
				if(pressArray[i] && strumsBlocked[i] != true)
					keyPressed(i);

		if (startedCountdown && !inCutscene && !boyfriend.stunned && generatedMusic)
		{
			if (notes.length > 0) {
				for (n in notes) { // I can't do a filter here, that's kinda awesome
					var canHit:Bool = (n != null && !strumsBlocked[n.noteData] && n.canBeHit
						&& n.mustPress && !n.tooLate && !n.wasGoodHit && !n.blockHit);

					if (guitarHeroSustains)
						canHit = canHit && n.parent != null && n.parent.wasGoodHit;

					if (canHit && n.isSustainNote) {
						var released:Bool = !holdArray[n.noteData];

						if (!released)
							goodNoteHit(n);
					}
				}
			}

			if (!holdArray.contains(true) || endingSong)
				playerDance();

			#if ACHIEVEMENTS_ALLOWED
			else checkForAchievement(['oversinging']);
			#end
		}

		// TO DO: Find a better way to handle controller inputs, this should work for now
		if((controls.controllerMode || strumsBlocked.contains(true)) && releaseArray.contains(true))
			for (i in 0...releaseArray.length)
				if(releaseArray[i] || strumsBlocked[i] == true)
					keyReleased(i);
	}

	function noteMiss(daNote:Note):Void { //You didn't hit the key and let it go offscreen, also used by Hurt Notes
		//Dupe note remove
		notes.forEachAlive(function(note:Note) {
			if (daNote != note && daNote.mustPress && daNote.noteData == note.noteData && daNote.isSustainNote == note.isSustainNote && Math.abs(daNote.strumTime - note.strumTime) < 1)
				invalidateNote(note);
		});

		noteMissCommon(daNote.noteData, daNote);
		if(daNote.noteType == 'qt-go-go-go-note') backend.vslice.NoteKinds.hit(daNote, [dad, boyfriend, gf], true);
		stagesFunc(function(stage:BaseStage) stage.noteMiss(daNote));
		var result:Dynamic = callOnLuas('noteMiss', [notes.members.indexOf(daNote), daNote.noteData, daNote.noteType, daNote.isSustainNote]);
		if(result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll) callOnHScript('noteMiss', [daNote]);
	}

	function noteMissPress(direction:Int = 1):Void //You pressed a key when there was no notes to press for this key
	{
		if(ClientPrefs.data.ghostTapping || (vsliceEvents != null && vsliceEvents.ignoreGhostMiss())) return;

		noteMissCommon(direction);
		FlxG.sound.play(Paths.soundRandom('missnote', 1, 3), FlxG.random.float(0.1, 0.2));
		stagesFunc(function(stage:BaseStage) stage.noteMissPress(direction));
		callOnScripts('noteMissPress', [direction]);
	}

	function noteMissCommon(direction:Int, note:Note = null)
	{
		// score and data
		var subtract:Float = pressMissDamage;
		if(note != null) subtract = note.missHealth;

		// GUITAR HERO SUSTAIN CHECK LOL!!!!
		if (note != null && guitarHeroSustains && note.parent == null) {
			if(note.tail.length > 0) {
				note.alpha = 0.35;
				for(childNote in note.tail) {
					childNote.alpha = note.alpha;
					childNote.missed = true;
					childNote.canBeHit = false;
					childNote.ignoreNote = true;
					childNote.tooLate = true;
				}
				note.missed = true;
				note.canBeHit = false;

				//subtract += 0.385; // you take more damage if playing with this gameplay changer enabled.
				// i mean its fair :p -Crow
				subtract *= (note.chartData != null ? note.chartData.tailCount : note.tail.length) + 1;
				// i think it would be fair if damage multiplied based on how long the sustain is -[REDACTED]
			}

			if (note.missed)
				return;
		}
		if (note != null && guitarHeroSustains && note.parent != null && note.isSustainNote) {
			if (note.missed)
				return;

			var parentNote:Note = note.parent;
			if (parentNote.wasGoodHit && parentNote.tail.length > 0) {
				for (child in parentNote.tail) if (child != note) {
					child.missed = true;
					child.canBeHit = false;
					child.ignoreNote = true;
					child.tooLate = true;
				}
			}
		}

		if(instakillOnMiss)
		{
			vocals.volume = 0;
			opponentVocals.volume = 0;
			doDeathCheck(true);
		}

		var lastCombo:Int = combo;
		if(!ClientPrefs.data.comboNotesOverall) combo = 0;

		health -= subtract * healthLoss;
		songScore -= 10 * (note != null ? note.chartDensity : 1);
		if(!endingSong) songMisses += note != null ? note.chartDensity : 1;
		totalPlayed += note != null ? note.chartDensity : 1;
		RecalculateRating(true);

		// play character anims
		var char:Character = boyfriend;
		if((note != null && note.gfNote) || (SONG.notes[curSection] != null && SONG.notes[curSection].gfSection)) char = gf;

		if(char != null && (note == null || !note.noMissAnimation) && char.hasMissAnimations)
		{
			var postfix:String = '';
			if(note != null) postfix = note.animSuffix;

			var animToPlay:String = singAnimations[Std.int(Math.abs(backend.MultiKey.singDirection(direction,totalColumns)))] + 'miss' + postfix;
			char.playAnim(animToPlay, true);

			if(!ClientPrefs.data.comboNotesOverall && char != gf && lastCombo > 5 && gf != null && gf.hasAnimation('sad'))
			{
				gf.playAnim('sad');
				gf.specialAnim = true;
			}
		}
		vocals.volume = 0;
	}

	function opponentNoteHit(note:Note):Void
	{
		var result:Dynamic = callOnLuas('opponentNoteHitPre', [luaNoteIndex(note), Math.abs(note.noteData), note.noteType, note.isSustainNote]);
		if(result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll) result = callOnHScript('opponentNoteHitPre', [note]);

		if(result == LuaUtils.Function_Stop) return;

		if (songName != 'tutorial')
			camZooming = true;

		if(note.noteType == 'qt-go-go-go-note') backend.vslice.NoteKinds.hit(note, [dad, boyfriend, gf]);
		if(note.noteType == 'Hey!' && dad.hasAnimation('hey'))
		{
			dad.playAnim('hey', true);
			dad.specialAnim = true;
			dad.heyTimer = 0.6;
		}
		else if(!note.noAnimation)
		{
			var char:Character = dad;
			var animToPlay:String = singAnimations[Std.int(Math.abs(backend.MultiKey.singDirection(note.noteData,totalColumns)))] + note.animSuffix;
			if(note.gfNote) char = gf;

			if(char != null)
			{
				var canPlay:Bool = true;
				if(note.isSustainNote)
				{
					var holdAnim:String = animToPlay + '-hold';
					if(char.animation.exists(holdAnim)) animToPlay = holdAnim;
					if(char.getAnimationName() == holdAnim || char.getAnimationName() == holdAnim + '-loop') canPlay = false;
				}

				if(canPlay) char.playAnim(animToPlay, true);
				char.holdTimer = 0;
			}
			if(extraChartCharacter != null)
			{
				var extraAnim = singAnimations[Std.int(Math.abs(backend.MultiKey.singDirection(note.noteData,totalColumns)))] + note.animSuffix;
				if(note.isSustainNote && extraChartCharacter.hasAnimation(extraAnim + '-hold')) extraAnim += '-hold';
				if(extraChartCharacter.hasAnimation(extraAnim)) extraChartCharacter.playAnim(extraAnim, true);
				extraChartCharacter.holdTimer = 0;
			}
		}

		if(opponentVocals.length <= 0) vocals.volume = 1;
		strumPlayAnim(true, Std.int(Math.abs(note.noteData)), Conductor.stepCrochet * 1.25 / 1000 / playbackRate);
		note.hitByOpponent = true;
		
		stagesFunc(function(stage:BaseStage) stage.opponentNoteHit(note));
		var result:Dynamic = callOnLuas('opponentNoteHit', [luaNoteIndex(note), Math.abs(note.noteData), note.noteType, note.isSustainNote]);
		if(result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll) callOnHScript('opponentNoteHit', [note]);

		if(!note.isSustainNote && ClientPrefs.data.comboNotesOverall)
		{
			combo += note.chartDensity;
			popUpNoteCounter();
		}
		if (!note.isSustainNote) invalidateNote(note);
	}

	public function goodNoteHit(note:Note):Void
	{
		if(note.wasGoodHit) return;
		if(cpuControlled && note.ignoreNote) return;

		var isSus:Bool = note.isSustainNote; //GET OUT OF MY HEAD, GET OUT OF MY HEAD, GET OUT OF MY HEAD
		var leData:Int = Math.round(Math.abs(note.noteData));
		var leType:String = note.noteType;

		var result:Dynamic = callOnLuas('goodNoteHitPre', [luaNoteIndex(note), leData, leType, isSus]);
		if(result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll) result = callOnHScript('goodNoteHitPre', [note]);

		if(result == LuaUtils.Function_Stop) return;

		note.wasGoodHit = true;

		if (note.hitsoundVolume > 0 && !note.hitsoundDisabled)
			FlxG.sound.play(Paths.sound(note.hitsound), note.hitsoundVolume);

		if(!note.hitCausesMiss) //Common notes
		{
			if(note.noteType == 'qt-go-go-go-note') backend.vslice.NoteKinds.hit(note, [dad, boyfriend, gf]);
			if(!note.noAnimation)
			{
				var animToPlay:String = singAnimations[Std.int(Math.abs(backend.MultiKey.singDirection(note.noteData,totalColumns)))] + note.animSuffix;

				var char:Character = boyfriend;
				var animCheck:String = 'hey';
				if(note.gfNote)
				{
					char = gf;
					animCheck = 'cheer';
				}

				if(char != null)
				{
					var canPlay:Bool = true;
					if(note.isSustainNote)
					{
						var holdAnim:String = animToPlay + '-hold';
						if(char.animation.exists(holdAnim)) animToPlay = holdAnim;
						if(char.getAnimationName() == holdAnim || char.getAnimationName() == holdAnim + '-loop') canPlay = false;
					}
	
					if(canPlay) char.playAnim(animToPlay, true);
					char.holdTimer = 0;

					if(note.noteType == 'Hey!')
					{
						if(char.hasAnimation(animCheck))
						{
							char.playAnim(animCheck, true);
							char.specialAnim = true;
							char.heyTimer = 0.6;
						}
					}
				}
			}

			if(!cpuControlled)
			{
				var spr = playerStrums.members[note.noteData];
				if(spr != null) spr.playAnim('confirm', true);
			}
			else strumPlayAnim(false, Std.int(Math.abs(note.noteData)), Conductor.stepCrochet * 1.25 / 1000 / playbackRate);
			vocals.volume = 1;

			if (!note.isSustainNote)
			{
				if(!note.ratingDisabled && (!cpuControlled || ClientPrefs.data.hudStyle == 'JS Engine'))
				{
					if(cpuControlled && SONG.jasperNoteRuns != null && note.chartData != null)
					{
						var records = note.chartBatch != null ? note.chartBatch : [note.chartData];
						for(record in records)
						{
							kadeNpsWatermark = Math.max(kadeNpsWatermark,record.strumTime);
							if(record.density > 1) kadeBatchedHitTimes.push({time:record.strumTime,first:record.firstTime,count:record.density});
							else kadeHitTimes.push(record.strumTime);
						}
					}
					else if(note.chartDensity > 1) kadeBatchedHitTimes.push({time:Conductor.songPosition,count:note.chartDensity});
					else kadeHitTimes.push(Conductor.songPosition);
				}
				combo += note.chartDensity;
				popUpScore(note);
			}
			var gainHealth:Bool = true; // prevent health gain, *if* sustains are treated as a singular note
			if (guitarHeroSustains && note.isSustainNote) gainHealth = false;
			if (gainHealth) health += note.hitHealth * healthGain * note.chartDensity;

		}
		else //Notes that count as a miss if you hit them (Hurt notes for example)
		{
			if(!note.noMissAnimation)
			{
				switch(note.noteType)
				{
					case 'Hurt Note':
						if(boyfriend.hasAnimation('hurt'))
						{
							boyfriend.playAnim('hurt', true);
							boyfriend.specialAnim = true;
						}
				}
			}

			noteMiss(note);
			if(!note.noteSplashData.disabled && !note.isSustainNote) spawnNoteSplashOnNote(note);
		}

		stagesFunc(function(stage:BaseStage) stage.goodNoteHit(note));
		var result:Dynamic = callOnLuas('goodNoteHit', [luaNoteIndex(note), leData, leType, isSus]);
		if(result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll) callOnHScript('goodNoteHit', [note]);
		if(!note.isSustainNote) invalidateNote(note);
	}

	public function invalidateNote(note:Note):Void {
		if(note == null || note.chartReleased) return;
		note.chartReleased = true;
		if(note.chartData != null)
		{
			note.chartData.wasGoodHit=note.wasGoodHit;note.chartData.missed=note.missed;
			var parent = note.chartData.parent;
			if(parent != null)
			{
				if(parent.live != null) parent.live.tail.remove(note);
				if(--parent.remainingTails <= 0) parent.live=null;
			}
		}
		if(note.chartBatch != null) for(data in note.chartBatch) {data.wasGoodHit=note.wasGoodHit || note.hitByOpponent;data.missed=note.missed;}
		note.kill();
		notes.remove(note, true);
		if(chartStreaming && chartPoolEnabled && note.chartPoolEligible)
		{
			while(chartNotePool.length <= note.noteData) chartNotePool.push([]);
			note.chartData=null;note.chartBatch=null;
			chartNotePool[note.noteData].push(note);
		}
		else note.destroy();
	}

	public function spawnNoteSplashOnNote(note:Note) {
		if(note != null) {
			var strum:StrumNote = playerStrums.members[note.noteData];
			if(strum != null)
				spawnNoteSplash(strum.x, strum.y, note.noteData, note, strum);
		}
	}

	public function spawnNoteSplash(x:Float = 0, y:Float = 0, ?data:Int = 0, ?note:Note, ?strum:StrumNote) {
		var limit = backend.PerformanceSettings.splashLimit();
		if(chartStreaming && limit < 0) limit = 32;
		if(limit == 0 || splashCooldown > 0 || (limit > 0 && grpNoteSplashes.countLiving() >= limit)) return;
		var splash:NoteSplash = grpNoteSplashes.recycle(NoteSplash);
		splash.babyArrow = strum;
		splash.spawnSplashNote(x, y, data, note);
		grpNoteSplashes.add(splash);
		if(splash.alive) splashCooldown = Math.max(backend.PerformanceSettings.splashInterval(),chartStreaming ? 1.0/60 : 0);
	}

	override function destroy() {
		characterFloat.clear();
		if(tutorialOpening != null) {tutorialOpening.destroy();tutorialOpening=null;}
		if(psychDialogue != null) {psychDialogue.finishThing=null;psychDialogue.destroy();psychDialogue=null;}
		if(dialogueView != null) {dialogueView.restore();dialogueView=null;}
		if(vsliceEvents != null) vsliceEvents.destroy();
		if (psychlua.CustomSubstate.instance != null)
		{
			closeSubState();
			resetSubState();
		}

		#if LUA_ALLOWED
		for (lua in luaArray)
		{
			lua.call('onDestroy', []);
			lua.stop();
		}
		luaArray = null;
		FunkinLua.customFunctions.clear();
		#end

		#if HSCRIPT_ALLOWED
		for (script in hscriptArray)
			if(script != null)
			{
				if(script.exists('onDestroy')) script.call('onDestroy');
				script.destroy();
			}

		hscriptArray = null;
		#end
		stagesFunc(function(stage:BaseStage) stage.destroy());

		#if VIDEOS_ALLOWED
		if(videoCutscene != null)
		{
			videoCutscene.destroy();
			videoCutscene = null;
		}
		#end

		FlxG.stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyPress);
		FlxG.stage.removeEventListener(KeyboardEvent.KEY_UP, onKeyRelease);

		FlxG.camera.setFilters([]);

		#if FLX_PITCH if(FlxG.sound.music != null) FlxG.sound.music.pitch = 1; #end
		FlxG.animationTimeScale = 1;

		clearChartPool();
		unspawnNotes = [];
		nextChartNote = 0;
		denseNpsBoundaries = [];
		kadeHitTimes = [];
		kadeBatchedHitTimes = [];
		Note.globalRgbShaders = [];
		backend.NoteTypesConfig.clearNoteTypesData();

		NoteSplash.configs.clear();
		instance = null;
		super.destroy();
	}

	var lastStepHit:Int = -1;
	override function stepHit()
	{
		super.stepHit();

		if(curStep == lastStepHit) {
			return;
		}

		lastStepHit = curStep;
		setOnScripts('curStep', curStep);
		callOnScripts('onStepHit');
	}

	var lastBeatHit:Int = -1;

	override function beatHit()
	{
		if(lastBeatHit >= curBeat) {
			//trace('BEAT HIT: ' + curBeat + ', LAST HIT: ' + lastBeatHit);
			return;
		}

		if (generatedMusic)
			notes.sort(FlxSort.byY, ClientPrefs.data.downScroll ? FlxSort.ASCENDING : FlxSort.DESCENDING);

		var style = IconBop.resolve(ClientPrefs.data.iconBopStyle, ClientPrefs.data.hudStyle);
		iconP1.bop(curBeat, Conductor.crochet / 1000, style, ClientPrefs.data.iconBopStrength, playbackRate, jasperHud != null ? 0.6 : 1);
		iconP2.bop(curBeat, Conductor.crochet / 1000, style, ClientPrefs.data.iconBopStrength, playbackRate, jasperHud != null ? 0.6 : 1);

		characterBopper(curBeat);
		if(vsliceEvents != null) vsliceEvents.beat(curBeat);

		super.beatHit();
		lastBeatHit = curBeat;

		setOnScripts('curBeat', curBeat);
		callOnScripts('onBeatHit');
	}

	public function characterBopper(beat:Int):Void
	{
		if (gf != null && beat % Math.round(gfSpeed * gf.danceEveryNumBeats) == 0 && !gf.getAnimationName().startsWith('sing') && !gf.stunned)
			gf.dance();
		if (boyfriend != null && beat % boyfriend.danceEveryNumBeats == 0 && !boyfriend.getAnimationName().startsWith('sing') && !boyfriend.stunned)
			boyfriend.dance();
		if (dad != null && beat % dad.danceEveryNumBeats == 0 && !dad.getAnimationName().startsWith('sing') && !dad.stunned)
			dad.dance();
		if (extraChartCharacter != null && beat % extraChartCharacter.danceEveryNumBeats == 0 && !extraChartCharacter.getAnimationName().startsWith('sing') && !extraChartCharacter.stunned)
			extraChartCharacter.dance();
	}

	public function playerDance():Void
	{
		var anim:String = boyfriend.getAnimationName();
		if(boyfriend.holdTimer > Conductor.stepCrochet * (0.0011 #if FLX_PITCH / FlxG.sound.music.pitch #end) * boyfriend.singDuration && anim.startsWith('sing') && !anim.endsWith('miss'))
			boyfriend.dance();
	}

	override function sectionHit()
	{
		if (SONG.notes[curSection] != null)
		{
			if (generatedMusic && !endingSong && !isCameraOnForcedPos)
				moveCameraSection();

			if (vsliceEvents == null && camZooming && FlxG.camera.zoom < 1.35 && cameraBeatZoomEnabled())
			{
				FlxG.camera.zoom += 0.015 * camZoomingMult;
				camHUD.zoom += 0.03 * camZoomingMult;
			}

			if (SONG.notes[curSection].changeBPM)
			{
				Conductor.bpm = SONG.notes[curSection].bpm;
				setOnScripts('curBpm', Conductor.bpm);
				setOnScripts('crochet', Conductor.crochet);
				setOnScripts('stepCrochet', Conductor.stepCrochet);
			}
			setOnScripts('mustHitSection', SONG.notes[curSection].mustHitSection);
			setOnScripts('altAnim', SONG.notes[curSection].altAnim);
			setOnScripts('gfSection', SONG.notes[curSection].gfSection);
		}
		super.sectionHit();

		setOnScripts('curSection', curSection);
		callOnScripts('onSectionHit');
	}

	#if LUA_ALLOWED
	public function startLuasNamed(luaFile:String)
	{
		#if MODS_ALLOWED
		var luaToLoad:String = Paths.modFolders(luaFile);
		if(!FileSystem.exists(luaToLoad))
			luaToLoad = Paths.getSharedPath(luaFile);

		if(FileSystem.exists(luaToLoad))
		#elseif sys
		var luaToLoad:String = Paths.getSharedPath(luaFile);
		if(OpenFlAssets.exists(luaToLoad))
		#end
		{
			for (script in luaArray)
				if(script.scriptName == luaToLoad) return false;

			new FunkinLua(luaToLoad);
			return true;
		}
		return false;
	}
	#end

	#if HSCRIPT_ALLOWED
	public function startHScriptsNamed(scriptFile:String)
	{
		#if MODS_ALLOWED
		var scriptToLoad:String = Paths.modFolders(scriptFile);
		if(!FileSystem.exists(scriptToLoad))
			scriptToLoad = Paths.getSharedPath(scriptFile);
		#else
		var scriptToLoad:String = Paths.getSharedPath(scriptFile);
		#end

		if(FileSystem.exists(scriptToLoad))
		{
			if (Iris.instances.exists(scriptToLoad)) return false;

			initHScript(scriptToLoad);
			return true;
		}
		return false;
	}

	public function initHScript(file:String)
	{
		var newScript:HScript = null;
		try
		{
			newScript = new HScript(null, file);
			if (newScript.exists('onCreate')) newScript.call('onCreate');
			trace('initialized hscript interp successfully: $file');
			hscriptArray.push(newScript);
		}
		catch(e:IrisError)
		{
			var pos:HScriptInfos = cast {fileName: file, showLine: false};
			Iris.error(Printer.errorToString(e, false), pos);
			var newScript:HScript = cast (Iris.instances.get(file), HScript);
			if(newScript != null)
				newScript.destroy();
		}
	}
	#end

	public function callOnScripts(funcToCall:String, args:Array<Dynamic> = null, ignoreStops = false, exclusions:Array<String> = null, excludeValues:Array<Dynamic> = null):Dynamic {
		var returnVal:Dynamic = LuaUtils.Function_Continue;
		if(args == null) args = [];
		if(exclusions == null) exclusions = [];
		if(excludeValues == null) excludeValues = [LuaUtils.Function_Continue];

		var result:Dynamic = callOnLuas(funcToCall, args, ignoreStops, exclusions, excludeValues);
		if(result == null || excludeValues.contains(result)) result = callOnHScript(funcToCall, args, ignoreStops, exclusions, excludeValues);
		return result;
	}

	public function callOnLuas(funcToCall:String, args:Array<Dynamic> = null, ignoreStops = false, exclusions:Array<String> = null, excludeValues:Array<Dynamic> = null):Dynamic {
		var returnVal:Dynamic = LuaUtils.Function_Continue;
		#if LUA_ALLOWED
		if(args == null) args = [];
		if(exclusions == null) exclusions = [];
		if(excludeValues == null) excludeValues = [LuaUtils.Function_Continue];

		var arr:Array<FunkinLua> = [];
		for (script in luaArray)
		{
			if(script.closed)
			{
				arr.push(script);
				continue;
			}

			if(exclusions.contains(script.scriptName))
				continue;

			var myValue:Dynamic = script.call(funcToCall, args);
			if((myValue == LuaUtils.Function_StopLua || myValue == LuaUtils.Function_StopAll) && !excludeValues.contains(myValue) && !ignoreStops)
			{
				returnVal = myValue;
				break;
			}

			if(myValue != null && !excludeValues.contains(myValue))
				returnVal = myValue;

			if(script.closed) arr.push(script);
		}

		if(arr.length > 0)
			for (script in arr)
				luaArray.remove(script);
		#end
		return returnVal;
	}

	public function callOnHScript(funcToCall:String, args:Array<Dynamic> = null, ?ignoreStops:Bool = false, exclusions:Array<String> = null, excludeValues:Array<Dynamic> = null):Dynamic {
		var returnVal:Dynamic = LuaUtils.Function_Continue;

		#if HSCRIPT_ALLOWED
		if(exclusions == null) exclusions = new Array();
		if(excludeValues == null) excludeValues = new Array();
		excludeValues.push(LuaUtils.Function_Continue);

		var len:Int = hscriptArray.length;
		if (len < 1)
			return returnVal;

		for(script in hscriptArray)
		{
			@:privateAccess
			if(script == null || !script.exists(funcToCall) || exclusions.contains(script.origin))
				continue;

			var callValue = script.call(funcToCall, args);
			if(callValue != null)
			{
				var myValue:Dynamic = callValue.returnValue;

				if((myValue == LuaUtils.Function_StopHScript || myValue == LuaUtils.Function_StopAll) && !excludeValues.contains(myValue) && !ignoreStops)
				{
					returnVal = myValue;
					break;
				}

				if(myValue != null && !excludeValues.contains(myValue))
					returnVal = myValue;
			}
		}
		#end

		return returnVal;
	}

	public function setOnScripts(variable:String, arg:Dynamic, exclusions:Array<String> = null) {
		if(exclusions == null) exclusions = [];
		setOnLuas(variable, arg, exclusions);
		setOnHScript(variable, arg, exclusions);
	}

	public function setOnLuas(variable:String, arg:Dynamic, exclusions:Array<String> = null) {
		#if LUA_ALLOWED
		if(exclusions == null) exclusions = [];
		for (script in luaArray) {
			if(exclusions.contains(script.scriptName))
				continue;

			script.set(variable, arg);
		}
		#end
	}

	public function setOnHScript(variable:String, arg:Dynamic, exclusions:Array<String> = null) {
		#if HSCRIPT_ALLOWED
		if(exclusions == null) exclusions = [];
		for (script in hscriptArray) {
			if(exclusions.contains(script.origin))
				continue;

			script.set(variable, arg);
		}
		#end
	}

	function strumPlayAnim(isDad:Bool, id:Int, time:Float) {
		var spr:StrumNote = null;
		if(isDad) {
			spr = opponentStrums.members[id];
		} else {
			spr = playerStrums.members[id];
		}

		if(spr != null) {
			spr.playAnim('confirm', true);
			spr.resetAnim = backend.NoteHitStyle.confirmSeconds(time,isDad);
		}
	}

	public var ratingName:String = '?';
	public var ratingPercent:Float;
	public var ratingFC:String;
	public function RecalculateRating(badHit:Bool = false, scoreBop:Bool = true) {
		setOnScripts('score', songScore);
		setOnScripts('misses', songMisses);
		setOnScripts('hits', songHits);
		setOnScripts('combo', combo);

		var ret:Dynamic = callOnScripts('onRecalculateRating', null, true);
		if(ret != LuaUtils.Function_Stop)
		{
			ratingName = '?';
			if(totalPlayed != 0) //Prevent divide by 0
			{
				// Rating Percent
				ratingPercent = Math.min(1, Math.max(0, totalNotesHit / totalPlayed));
				//trace((totalNotesHit / totalPlayed) + ', Total: ' + totalPlayed + ', notes hit: ' + totalNotesHit);

				// Rating Name
				ratingName = ratingStuff[ratingStuff.length-1][0]; //Uses last string
				if(ratingPercent < 1)
					for (i in 0...ratingStuff.length-1)
						if(ratingPercent < ratingStuff[i][1])
						{
							ratingName = ratingStuff[i][0];
							break;
						}
			}
			fullComboFunction();
		}
		setOnScripts('rating', ratingPercent);
		setOnScripts('ratingName', ratingName);
		setOnScripts('ratingFC', ratingFC);
		setOnScripts('totalPlayed', totalPlayed);
		setOnScripts('totalNotesHit', totalNotesHit);
		updateScore(badHit, scoreBop); // score will only update after rating is calculated, if it's a badHit, it shouldn't bounce
	}

	#if ACHIEVEMENTS_ALLOWED
	private function checkForAchievement(achievesToCheck:Array<String> = null)
	{
		if(chartingMode || chartTestMode || offlineRendering) return;

		var usedPractice:Bool = (ClientPrefs.getGameplaySetting('practice') || ClientPrefs.getGameplaySetting('botplay'));
		if(cpuControlled) return;

		for (name in achievesToCheck) {
			if(!Achievements.exists(name)) continue;

			var unlock:Bool = false;
			if (name != WeekData.getWeekFileName() + '_nomiss') // common achievements
			{
				switch(name)
				{
					case 'ur_bad':
						unlock = (ratingPercent < 0.2 && !practiceMode);

					case 'ur_good':
						unlock = (ratingPercent >= 1 && !usedPractice);

					case 'oversinging':
						unlock = (boyfriend.holdTimer >= 10 && !usedPractice);

					case 'hype':
						unlock = (!boyfriendIdled && !usedPractice);

					case 'two_keys':
						unlock = (!usedPractice && keysPressed.length <= 2);

					case 'toastie':
						unlock = (!ClientPrefs.data.cacheOnGPU && !ClientPrefs.data.shaders && ClientPrefs.data.lowQuality && !ClientPrefs.data.antialiasing);

					#if BASE_GAME_FILES
					case 'spamguy':
						unlock = (songName == 'spamtrack' && !usedPractice);
					#end
				}
			}
			else // any FC achievements, name should be "weekFileName_nomiss", e.g: "week3_nomiss";
			{
				if(isStoryMode && campaignMisses + songMisses < 1 && Difficulty.getString().toUpperCase() == 'NORMAL'
					&& storyPlaylist.length <= 1 && !changedDifficulty && !usedPractice)
					unlock = true;
			}

			if(unlock) Achievements.unlock(name);
		}
	}
	#end

	#if (!flash && sys)
	public var runtimeShaders:Map<String, Array<String>> = new Map<String, Array<String>>();
	#end
	public function createRuntimeShader(shaderName:String):ErrorHandledRuntimeShader
	{
		#if (!flash && sys)
		if(!ClientPrefs.data.shaders) return new ErrorHandledRuntimeShader(shaderName);

		if(!runtimeShaders.exists(shaderName) && !initLuaShader(shaderName))
		{
			FlxG.log.warn('Shader $shaderName is missing!');
			return new ErrorHandledRuntimeShader(shaderName);
		}

		var arr:Array<String> = runtimeShaders.get(shaderName);
		return new ErrorHandledRuntimeShader(shaderName, arr[0], arr[1]);
		#else
		FlxG.log.warn("Platform unsupported for Runtime Shaders!");
		return null;
		#end
	}

	public function initLuaShader(name:String, ?glslVersion:Int = 120)
	{
		if(!ClientPrefs.data.shaders) return false;

		#if (!flash && sys)
		if(runtimeShaders.exists(name))
		{
			FlxG.log.warn('Shader $name was already initialized!');
			return true;
		}

		for (folder in Mods.directoriesWithFile(Paths.getSharedPath(), 'shaders/'))
		{
			var frag:String = folder + name + '.frag';
			var vert:String = folder + name + '.vert';
			var found:Bool = false;
			if(FileSystem.exists(frag))
			{
				frag = File.getContent(frag);
				found = true;
			}
			else frag = null;

			if(FileSystem.exists(vert))
			{
				vert = File.getContent(vert);
				found = true;
			}
			else vert = null;

			if(found)
			{
				runtimeShaders.set(name, [frag, vert]);
				//trace('Found shader $name!');
				return true;
			}
		}
			#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
			addTextToDebug('Missing shader $name .frag AND .vert files!', FlxColor.RED);
			#else
			FlxG.log.warn('Missing shader $name .frag AND .vert files!');
			#end
		#else
		FlxG.log.warn('This platform doesn\'t support Runtime Shaders!');
		#end
		return false;
	}
}
