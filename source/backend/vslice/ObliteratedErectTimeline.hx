package backend.vslice;

import flixel.group.FlxSpriteGroup;
import objects.Character;
#if VIDEOS_ALLOWED
import hxvlc.flixel.FlxVideoSprite;
#end

/** The song-specific cues in QT Rewired's ObliteratedErectSong HXC script. */
@:access(states.PlayState)
class ObliteratedErectTimeline
{
	static inline var MID_START = 149673.0;
	static inline var EDIT_START = 153800.0;
	static inline var EDIT_END = 178766.667;
	var state:PlayState;
	var started = false;
	var startPosition:Float;
	var releaseTime:Float;
	var revealTime:Float;
	var endingSoundTime:Float;
	var introFrames = 0;
	var introFps = 24.0;
	var introEnd = 0.0;
	var introOwned = false;
	var endingOwned = false;
	var originalSkipDance:Bool;
	var introSound:FlxSound;
	var endingSound:FlxSound;
	var blackout:FlxSprite;
	var hud:Array<{sprite:FlxSprite, alpha:Float}> = [];
	var player:Array<{sprite:objects.StrumNote, x:Float, alpha:Float, visible:Bool}> = [];
	var opponent:Array<{sprite:objects.StrumNote, alpha:Float, visible:Bool}> = [];
	var centerShift = 0.0;
	var botplayAlpha = 1.0;
	var previousTime = -1.0;
	#if VIDEOS_ALLOWED
	var mid:ObliteratedClip;
	var edit:ObliteratedClip;
	#end

	public static function matches():Bool
	{
		var song = PlayState.SONG;
		if(song == null || song.stage != 'qtStageObliteratedErect') return false;
		var entry = VSliceMods.getEntry(song.song);
		var id = entry != null ? entry.id : Paths.formatToSongPath(song.song);
		return (id == 'obliterated' || id == 'obliterated--erect' || id == 'obliterated-erect')
			&& Paths.fileExists('scripts/songs/obliterated-erect.hxc', TEXT);
	}

	public function new(state:PlayState)
	{
		this.state = state;
		startPosition = Math.max(0, PlayState.startOnTime);
		releaseTime = Conductor.beatToSeconds(34 / 4);
		revealTime = Conductor.beatToSeconds(112 / 4);
		endingSoundTime = Conductor.beatToSeconds(456);
		originalSkipDance = state.dad.skipDance;
		if(state.dad.hasAnimation('intro-erect'))
		{
			var previous = state.dad.getAnimationName();
			state.dad.playAnim('intro-erect', true);
			#if flxanimate
			if(state.dad.isAnimateAtlas) {introFrames = state.dad.atlas.anim.length; introFps = state.dad.atlas.anim.framerate;}
			else
			#end
			{introFrames = state.dad.animation.curAnim.frames.length; introFps = state.dad.animation.curAnim.frameRate;}
			if(previous != null) state.dad.playAnim(previous, true);
		}
		introEnd = releaseTime + introFrames * 1000 / Math.max(1, introFps);
		// Singing must take precedence once the opponent's chart begins.
		for(section in PlayState.SONG.notes) for(note in section.sectionNotes)
		{
			var pressed = note[1] < 4 ? section.mustHitSection : !section.mustHitSection;
			if(!pressed && note[0] >= releaseTime) introEnd = Math.min(introEnd, note[0]);
		}
		#if VIDEOS_ALLOWED
		mid = new ObliteratedClip(state, 'obliteratedErectMid', MID_START, EDIT_START);
		edit = new ObliteratedClip(state, 'obliteratedErectEdit', EDIT_START, EDIT_END);
		#end
	}

	public function songStart():Void
	{
		started = true;
		if(state.botplayTxt != null) botplayAlpha = state.botplayTxt.alpha;
		introSound = loadSound('gameplay/introObliteratedErect');
		endingSound = loadSound('gameplay/endingObliteratedErect');
		if(state.timeBar != null) {FlxTween.cancelTweensOf(state.timeBar); state.timeBar.alpha = 1;}
		if(state.timeTxt != null) {FlxTween.cancelTweensOf(state.timeTxt); state.timeTxt.alpha = 1;}
		function remember(sprite:FlxSprite):Void
		{
			if(sprite == null) return;
			if(Std.isOfType(sprite, FlxSpriteGroup))
			{
				for(child in (cast sprite:FlxSpriteGroup).members) remember(child);
				return;
			}
			hud.push({sprite:sprite, alpha:sprite.alpha});
		}
		remember(state.healthBar); remember(state.vSliceHealthBarBG); remember(state.jasperHud);
		remember(state.scoreTxt); remember(state.iconP1); remember(state.iconP2);
		remember(state.kadeWatermark); remember(state.kadeJudgementCounter);
		remember(state.codenameScoreTxt); remember(state.codenameMissesTxt); remember(state.codenameAccuracyTxt);
		// Native HUD additions should follow the same cinematic fade as the original HUD.
		remember(state.timeBar);
		if(state.timeTxt != null) hud.push({sprite:state.timeTxt, alpha:1});
		for(strum in state.playerStrums.members) if(strum != null) player.push({sprite:strum, x:strum.x, alpha:strum.alpha, visible:strum.visible});
		for(strum in state.opponentStrums.members) if(strum != null) opponent.push({sprite:strum, alpha:strum.alpha, visible:strum.visible});
		if(player.length > 0)
		{
			var left = Math.POSITIVE_INFINITY, right = Math.NEGATIVE_INFINITY;
			for(saved in player) {left = Math.min(left, saved.x); right = Math.max(right, saved.x + saved.sprite.width);}
			centerShift = (state.camHUD.width - left - right) / 2;
		}
		blackout = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		blackout.scrollFactor.set(); blackout.origin.set(); blackout.cameras = [state.camGame];
		state.insert(Std.int(Math.max(0, state.members.indexOf(state.uiGroup))), blackout);
		update(0);
	}

	static function ramp(time:Float, start:Float, duration:Float):Float
		return FlxMath.bound((time - start) / duration, 0, 1);

	public function hudAlphaAt(time:Float, opponentSide:Bool = false):Float
	{
		if(time < revealTime) return 0;
		if(time < 148300) return FlxEase.quadInOut(ramp(time, revealTime, 2500));
		if(time < 152300) return 1 - FlxEase.quadInOut(ramp(time, 148300, 1800));
		if(opponentSide) return 0;
		if(time < 179200) return FlxEase.quadInOut(ramp(time, 152300, 2900));
		return 1 - FlxEase.quadInOut(ramp(time, 179200, 5000));
	}

	public static function blackoutAt(time:Float):Float
	{
		if(time < 147900) return 1 - ramp(time, 0, 12500);
		if(time < 178545) return ramp(time, 147900, 1773);
		if(time < 189600) return 1 - ramp(time, 178545, 9500);
		return ramp(time, 189600, 4650);
	}

	public function ignoreGhostMiss():Bool return Conductor.songPosition < revealTime || Conductor.songPosition >= EDIT_END;

	public function update(elapsed:Float):Void
	{
		if(!started || state == null || state.paused || state.isDead) return;
		var time = Conductor.songPosition;
		var backwards = previousTime >= 0 && time < previousTime - 100;
		#if VIDEOS_ALLOWED
		if(backwards) {mid.reset(); edit.reset();}
		mid.update(time, elapsed, state.playbackRate); edit.update(time, elapsed, state.playbackRate);
		#end
		if(backwards) releaseCharacter();
		updateIntro(time);
		if(time >= EDIT_END && !endingOwned && state.dad.hasAnimation('tsundere'))
		{
			endingOwned = true; state.dad.skipDance = true;
			state.dad.playAnim('tsundere', true); state.dad.specialAnim = true;
		}
		var alpha = hudAlphaAt(time);
		for(saved in hud) saved.sprite.alpha = saved.alpha * alpha;
		if(state.botplayTxt != null) state.botplayTxt.alpha = botplayAlpha * alpha * (1 - Math.sin(Math.PI * state.botplaySine / 180));
		var centered = time >= 152220;
		for(saved in player) {saved.sprite.x = saved.x + (centered ? centerShift : 0); saved.sprite.alpha = saved.alpha * alpha;}
		for(saved in opponent) {saved.sprite.alpha = saved.alpha * hudAlphaAt(time, true); saved.sprite.visible = saved.visible && !centered;}
		var zoom = Math.max(0.05, state.camGame.zoom);
		blackout.setPosition(-state.camGame.width / zoom, -state.camGame.height / zoom);
		blackout.scale.set(state.camGame.width * (3 / zoom + 1), state.camGame.height * (3 / zoom + 1));
		blackout.alpha = blackoutAt(time);
		#if VIDEOS_ALLOWED
		// A missing or undecodable video must leave the live stage usable.
		if((time >= MID_START && time < EDIT_START && mid.failed) || (time >= EDIT_START && time < EDIT_END && edit.failed)) blackout.alpha = 0;
		#end
		syncSound(introSound, time, 0, startPosition <= 0);
		syncSound(endingSound, time, endingSoundTime, true);
		previousTime = time;
	}

	function updateIntro(time:Float):Void
	{
		if(introFrames <= 0 || time >= introEnd)
		{
			if(introOwned) releaseCharacter();
			return;
		}
		if(!introOwned) {introOwned = true; state.dad.playAnim('intro-erect', true); state.dad.specialAnim = true; state.dad.skipDance = true;}
		var frame = Std.int(FlxMath.bound(Math.floor(Math.max(0, time - releaseTime) * introFps / 1000), 0, introFrames - 1));
		state.dad.animPaused = true;
		#if flxanimate
		if(state.dad.isAnimateAtlas) {state.dad.atlas.anim.curFrame = frame; state.dad.atlas.update(0);}
		else
		#end
		state.dad.animation.curAnim.curFrame = frame;
	}

	function releaseCharacter():Void
	{
		if(!introOwned && !endingOwned) return;
		var controlledPose = state.dad.getAnimationName() == 'intro-erect' || state.dad.getAnimationName() == 'tsundere';
		state.dad.skipDance = originalSkipDance; state.dad.specialAnim = false; state.dad.animPaused = false;
		introOwned = endingOwned = false;
		if(controlledPose) state.dad.dance();
	}

	function loadSound(key:String):FlxSound
	{
		if(!Paths.fileExists('sounds/' + key + '.ogg', SOUND)) return null;
		var sound = new FlxSound().loadEmbedded(Paths.sound(key));
		FlxG.sound.list.add(sound);
		return sound;
	}
	function syncSound(sound:FlxSound, time:Float, cue:Float, enabled:Bool):Void
	{
		if(sound == null) return;
		var local = time - cue;
		if(!enabled || local < 0 || local >= sound.length) {if(sound.playing) sound.stop(); return;}
		#if FLX_PITCH sound.pitch = state.playbackRate; #end
		if(!sound.playing) sound.play(true, local);
		else if(Math.abs(sound.time - local) > 150) sound.time = local;
	}

	public function pause():Void
	{
		if(introSound != null) introSound.pause(); if(endingSound != null) endingSound.pause();
		#if VIDEOS_ALLOWED mid.pause(); edit.pause(); #end
	}
	public function resume():Void {update(0);}
	public function destroy():Void
	{
		if(state == null) return;
		releaseCharacter();
		for(saved in hud) saved.sprite.alpha = saved.alpha;
		for(saved in player) {saved.sprite.x = saved.x; saved.sprite.alpha = saved.alpha;}
		for(saved in opponent) {saved.sprite.alpha = saved.alpha; saved.sprite.visible = saved.visible;}
		if(state.botplayTxt != null) state.botplayTxt.alpha = botplayAlpha;
		for(sound in [introSound, endingSound]) if(sound != null) {FlxG.sound.list.remove(sound); sound.destroy();}
		#if VIDEOS_ALLOWED mid.destroy(); edit.destroy(); #end
		if(blackout != null) {state.remove(blackout); blackout.destroy(); blackout = null;}
		hud = []; player = []; opponent = []; introSound = endingSound = null; state = null;
	}
}

#if VIDEOS_ALLOWED
/** Owns a decoder only around its cue, and synchronizes it to the song clock. */
class ObliteratedClip
{
	var state:PlayState;
	var key:String;
	public var start(default, null):Float;
	public var end(default, null):Float;
	public var sprite(default, null):FlxVideoSprite;
	public var ready(default, null) = false;
	public var failed(default, null) = false;
	var completed = false;
	var wanted = false;
	var showing = false;
	var currentTime = 0.0;
	var currentRate = 1.0;
	var syncClock = 0.0;
	var previousTime = -1.0;

	public function new(state:PlayState, key:String, start:Float, end:Float)
	{
		this.state = state; this.key = key; this.start = start; this.end = end;
	}
	function prepare():Void
	{
		if(sprite != null || failed || completed) return;
		var path = Paths.video(key);
		if(!FileSystem.exists(path)) {failed = true; trace('Missing QT Rewired video: $path'); return;}
		var current = sprite = new FlxVideoSprite();
		current.cameras = [state.camHUD]; current.scrollFactor.set(); current.visible = false; current.volumeAdjust = 0;
		current.bitmap.onFormatSetup.add(function() {
			if(sprite != current || current.bitmap.bitmapData == null) return;
			var ratio = Math.min(state.camHUD.width / current.bitmap.bitmapData.width, state.camHUD.height / current.bitmap.bitmapData.height);
			current.setGraphicSize(Math.round(current.bitmap.bitmapData.width * ratio), Math.round(current.bitmap.bitmapData.height * ratio));
			current.updateHitbox(); current.setPosition((state.camHUD.width - current.width) / 2, (state.camHUD.height - current.height) / 2);
			ready = true;
			current.bitmap.rate = currentRate;
			current.bitmap.time = haxe.Int64.fromFloat(wanted ? Math.max(0, currentTime - start) : 0);
			if(!wanted || state.paused) current.pause(); else current.resume();
		});
		current.bitmap.onEndReached.add(function() {if(sprite == current) {completed = true; current.visible = false;}});
		current.bitmap.onEncounteredError.add(function(message) {if(sprite == current) {failed = true; current.visible = false; trace('QT Rewired video $key: $message');}});
		state.insert(Std.int(Math.max(0, state.members.indexOf(state.uiGroup))), current);
		if(!current.load(path) || !current.play()) {failed = true; trace('Could not start QT Rewired video: $path');}
	}
	public function update(time:Float, elapsed:Float, rate:Float):Void
	{
		currentTime = time; currentRate = rate;
		wanted = time >= start && time < end && !completed;
		// libVLC can take several seconds to initialize on its first use. Keep the
		// warm-up margin in real seconds even when the song is played faster.
		if(time < start - 5000 * Math.max(1, rate) || time >= end || failed || completed) {release(); return;}
		prepare();
		if(sprite == null) return;
		sprite.visible = wanted;
		if(ready)
		{
			if(sprite.bitmap.rate != rate) sprite.bitmap.rate = rate;
			syncClock += elapsed;
			if(wanted)
			{
				if(!showing || (previousTime >= 0 && Math.abs(time - previousTime) > 500))
				{sprite.bitmap.time = haxe.Int64.fromFloat(time - start); syncClock = 0;}
				else if(syncClock >= 0.5)
				{
					if(Math.abs(haxe.Int64.toInt(sprite.bitmap.time) - (time - start)) > 150) sprite.bitmap.time = haxe.Int64.fromFloat(time - start);
					syncClock = 0;
				}
				if(!sprite.bitmap.isPlaying) sprite.resume();
			}
			else sprite.pause();
		}
		showing = wanted; previousTime = time;
	}
	public function pause():Void {if(sprite != null) sprite.pause();}
	public function reset():Void {release(); completed = failed = false; previousTime = -1;}
	function release():Void
	{
		var current = sprite; sprite = null; ready = showing = false;
		if(current != null) {state.remove(current); current.destroy();}
	}
	public function destroy():Void {release(); state = null;}
}
#end
