package backend;

import backend.vslice.Format;
import psychlua.ModchartSprite;

@:access(states.PlayState)
class VSliceEvents
{
	public var bopRate:Int = 4;
	public var bopIntensity:Float = 1;
	var zoomTween:FlxTween;
	var focusTween:FlxTween;
	var scrollTweens:Array<FlxTween> = [];
	var playerScroll = {speed: 1.0};
	var opponentScroll = {speed: 1.0};
	var unsupported:Map<String, Bool> = [];
	var rewired:backend.vslice.QTRewiredEvents;

	public function setup():Void
	{
		if(Paths.fileExists('scripts/events/SawbladeEvent.hxc', TEXT) || backend.vslice.ObliteratedErectTimeline.matches())
		{
			rewired = new backend.vslice.QTRewiredEvents(state);
			rewired.setup();
		}
	}
	public function update(elapsed:Float):Void {if(rewired != null) rewired.update(elapsed);}
	public function skipCountdown():Bool return rewired != null && rewired.skipCountdown();
	public function songStart():Void {if(rewired != null) rewired.songStart();}
	public function pause():Void {if(rewired != null) rewired.pause();}
	public function gameOver():Void {if(rewired != null) rewired.gameOver();}
	public function resume():Void {if(rewired != null) rewired.resume();}
	public function ignoreGhostMiss():Bool return rewired != null && rewired.ignoreGhostMiss();
	public function scrollMultiplier(player:Bool):Float return player ? playerScroll.speed : opponentScroll.speed;
	var state:PlayState;
	var stage:StageData.StageFile;

	public function new(state:PlayState, stage:StageData.StageFile)
	{
		this.state = state;
		this.stage = stage;
	}

	public function trigger(name:String, json:String, ?eventTime:Float)
	{
		var data:Dynamic = haxe.Json.parse(json);
		var duration = Math.max(0, Format.number(Format.field(data, 'duration'))) * Conductor.stepCrochet / 1000 / state.playbackRate;
		var easing:String = Format.field(data, 'ease', 'linear');
		if(easing != 'linear' && easing != 'INSTANT' && !~/(InOut|In|Out)$/.match(easing)) easing += Std.string(Format.field(data, 'easeDir', 'InOut'));
		var ease:Float->Float = Reflect.field(FlxEase, easing);
		if(ease == null) ease = FlxEase.linear;
		if(ModStates.call(state, 'onVSliceEvent', [name, data]) == psychlua.LuaUtils.Function_Stop) return;
		if(rewired != null && rewired.trigger(name, data, eventTime == null ? Conductor.songPosition : eventTime)) return;
		switch(name)
		{
			case 'ScrollSpeed':
				if(state.songSpeedType == 'constant') return;
				var speed = Math.max(0.01, Format.number(Format.field(data, 'scroll'), 1));
				if(Format.field(data, 'absolute', false)) speed /= Math.max(0.01, PlayState.SONG.speed);
				var side = Std.string(Format.field(data, 'strumline', 'both')).toLowerCase();
				for(target in (side == 'player' ? [playerScroll] : side == 'opponent' ? [opponentScroll] : [playerScroll, opponentScroll]))
				{
					FlxTween.cancelTweensOf(target);
					if(duration == 0 || easing == 'INSTANT') target.speed = speed;
					else scrollTweens.push(FlxTween.tween(target, {speed: speed}, duration, {ease: ease}));
				}
			case 'FocusCamera':
				if(focusTween != null) focusTween.cancel();
				var target = Std.int(Format.number(Format.field(data, 'char', data), -1));
				var character = target == 0 ? state.boyfriend : target == 1 ? state.dad : target == 2 ? state.gf : null;
				var pos = target == 0 ? state.boyfriendCameraOffset : target == 1 ? state.opponentCameraOffset : state.girlfriendCameraOffset;
				var x = Format.number(Format.field(data, 'x'));
				var y = Format.number(Format.field(data, 'y'));
				if(character != null)
				{
					x += backend.vslice.CharacterPlacement.focusX(character, pos);
					y += backend.vslice.CharacterPlacement.focusY(character, pos);
				}
				state.isCameraOnForcedPos = true;
				if(duration == 0 || easing == 'INSTANT') state.camFollow.setPosition(x, y);
				else focusTween = FlxTween.tween(state.camFollow, {x: x, y: y}, duration, {ease: ease});
			case 'ZoomCamera':
				if(zoomTween != null) zoomTween.cancel();
				var zoom = Format.number(Format.field(data, 'zoom'), 1);
				if(Format.field(data, 'mode', 'stage') == 'stage') zoom *= stage.defaultZoom;
				zoom = Math.max(0.05, zoom);
				if(duration == 0 || easing == 'INSTANT') state.defaultCamZoom = zoom;
				else zoomTween = FlxTween.tween(state, {defaultCamZoom: zoom}, duration, {ease: ease});
			case 'SetCameraBop':
				bopRate = Std.int(Math.max(0, Format.number(Format.field(data, 'rate'), 4)));
				bopIntensity = Format.number(Format.field(data, 'intensity'), 1);
			case 'PlayAnimation':
				var target:String = Std.string(Format.field(data, 'target', 'bf'));
				var character = switch(target) {case 'bf', 'boyfriend', '0': state.boyfriend; case 'dad', 'opponent', '1': state.dad; case 'gf', 'girlfriend', '2': state.gf; default: null;};
				var anim:String = Format.field(data, 'anim', 'idle');
				if(character != null)
				{
					character.playAnim(anim, true);
					character.specialAnim = Format.field(data, 'force', false);
				}
				else
				{
					var prop:Dynamic = state.variables.get('vslice_' + target);
					if(prop != null) prop.playAnim(anim, true);
				}
			default:
				if(!unsupported.exists(name)) {unsupported.set(name, true); trace('Unsupported V-Slice event (reported once): ' + name);}
		}
	}

	public function beat(beat:Int)
	{
		if(rewired != null) rewired.beat(beat);
		if(bopRate > 0 && beat % bopRate == 0 && state.camZooming && state.cameraBeatZoomEnabled())
		{
			state.camGame.zoom += 0.015 * bopIntensity;
			state.camHUD.zoom += 0.03 * bopIntensity;
		}
		if(stage.objects != null)
			for(data in stage.objects)
			{
				var every = Format.number(data.danceEvery);
				if(every <= 0 || beat % every != 0) continue;
				var sprite:Dynamic = state.variables.get(data.name);
				#if flxanimate
				if(Std.isOfType(sprite, objects.VSliceStageSprite))
				{
					(cast sprite:objects.VSliceStageSprite).dance(Std.int(beat / every));
					continue;
				}
				#end
				var prop:ModchartSprite = cast sprite;
				if(prop != null && prop.animation.curAnim != null)
				{
					var name = prop.animation.exists('danceLeft') && prop.animation.exists('danceRight') ?
						(Std.int(beat / every) % 2 == 0 ? 'danceLeft' : 'danceRight') : prop.animation.curAnim.name;
					prop.playAnim(name, true);
				}
			}
	}

	public function destroy()
	{
		for(tween in scrollTweens) tween.cancel();
		scrollTweens = [];
		if(rewired != null) rewired.destroy();
		if(zoomTween != null) zoomTween.cancel();
		if(focusTween != null) focusTween.cancel();
	}
}
