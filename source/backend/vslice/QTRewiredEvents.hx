package backend.vslice;

import objects.Character;
import objects.VideoSprite;

/** Native adapters for the events shipped in QT Rewired's HXC stage/song scripts. */
@:access(states.PlayState)
class QTRewiredEvents
{
	var state:PlayState;
	var obliterated:ObliteratedErectTimeline;
	var mode:String = 'Killer';
	var redPulse:Bool = false;
	var tweens:Array<FlxTween> = [];
	var pending:Array<{time:Float, action:Void->Void}> = [];
	var hudAlpha:Array<{sprite:FlxSprite, alpha:Float}> = [];
	var video:VideoSprite;
	var videoActive:Bool = false;
	var videoReady:Bool = false;
	var videoStartTime:Float = 0;
	var dodgeText:FlxText;
	var hitTimes:Array<Float> = [];
	var nextAttack:Int = 0;
	var dodged:Array<Bool> = [];
	#if flxanimate
	var warning:psychlua.ModchartAnimateSprite;
	var saw:psychlua.ModchartAnimateSprite;
	#end
	public function new(state:PlayState) this.state = state;
	function prop(name:String):FlxSprite return cast state.variables.get('vslice_' + name);
	public function setup():Void
	{
		if(ObliteratedErectTimeline.matches()) obliterated = new ObliteratedErectTimeline(state);
		if(prop('tvLights') != null)
		{
			for(name in ['blackScreen', 'blackScreenVideo', 'spotLight', 'redScreen', 'blackScreenR'])
				if(prop(name) != null) prop(name).alpha = 0;
			changeStage('Killer');
		}
		if(PlayState.SONG.events != null)
			for(event in PlayState.SONG.events)
				for(content in (cast event[1]:Array<Dynamic>))
					if(content[0] == 'V-Slice Event' && content[1] == 'cutsceneVideo') {prepareVideo(); return;}
	}
	public function skipCountdown():Bool return obliterated != null;
	public function songStart():Void {if(obliterated != null) obliterated.songStart();}
	public function pause():Void {if(obliterated != null) obliterated.pause();}
	public function gameOver():Void {if(obliterated != null) {obliterated.destroy(); obliterated = null;}}
	public function resume():Void {if(obliterated != null) obliterated.resume();}
	public function ignoreGhostMiss():Bool return obliterated != null && obliterated.ignoreGhostMiss();
	function prepareVideo():Void
	{
		#if VIDEOS_ALLOWED
		if(video != null || !FileSystem.exists(Paths.video('cutscene'))) return;
		video = new VideoSprite(Paths.video('cutscene'), true, false);
		video.cameras = [state.camHUD]; video.visible = false; videoReady = false;
		var current = video;
		current.videoSprite.bitmap.onFormatSetup.add(function() {
			current.videoSprite.setGraphicSize(state.camHUD.width);
			current.videoSprite.updateHitbox();
			current.videoSprite.setPosition((state.camHUD.width - current.videoSprite.width) / 2, (state.camHUD.height - current.videoSprite.height) / 2);
			videoReady = true;
			if(!videoActive) {current.pause(); current.videoSprite.bitmap.time = 0;}
			else current.videoSprite.bitmap.time = haxe.Int64.fromFloat(Math.max(0, Conductor.songPosition - videoStartTime));
		});
		current.finishCallback = function() {video = null; videoActive = false; state.videoCutscene = null; fadeHud(true);};
		current.videoSprite.bitmap.rate = state.playbackRate;
		current.play();
		#end
	}
	public function trigger(name:String, data:Dynamic, time:Float):Bool
	{
		switch(name)
		{
			case 'changeStage': changeStage(Std.string(Format.field(data, 'char', 'Killer')));
			case 'blackIn': if(prop('blackScreenR') != null) prop('blackScreenR').alpha = 1;
			case 'sawKB': startSaw(data, time);
			case 'fadeStart': fadeHud(false);
			case 'cutsceneVideo':
				#if VIDEOS_ALLOWED
				prepareVideo();
				if(video != null && !videoActive)
				{
					videoActive = true; videoStartTime = time;
					video.visible = true; state.videoCutscene = video;
					video.videoSprite.bitmap.rate = state.playbackRate;
					if(videoReady) video.videoSprite.bitmap.time = haxe.Int64.fromFloat(Math.max(0, Conductor.songPosition - time));
					video.resume();
					state.insert(Std.int(Math.max(0, state.members.indexOf(state.noteGroup))), video);
				}
				#end
			case 'cutsceneVideoOut':
				#if VIDEOS_ALLOWED
				if(video != null) {video.destroy(); video = null; state.videoCutscene = null;}
				videoActive = false; videoReady = false;
				#end
				fadeHud(true);
			default: return false;
		}
		return true;
	}
	function changeStage(value:String):Void
	{
		if(prop('tvLights') == null) return;
		mode = value;
		for(name in ['lightOverlay', 'tvLights'])
		{
			var sprite = prop(name);
			if(sprite != null && sprite.animation.exists(value)) sprite.animation.play(value, true);
		}
		for(name in ['tvStaticLeft', 'tvStaticRight', 'blueScreen', 'warningScreen'])
		{
			var sprite = prop(name);
			if(sprite == null) continue;
			FlxTween.cancelTweensOf(sprite);
			sprite.alpha = 1;
			sprite.visible = name.startsWith('tvStatic') ? value == 'Killer' : name == 'blueScreen' ? value == 'Blue' : value == 'Red';
		}
		prop('tvLights').visible = true; prop('tvLights').alpha = 1;
		var color = value == 'Blue' ? 0xFF4B96C2 : value == 'Red' ? 0xFFCE2029 : 0xFFB09AB1;
		for(name in ['tvShine', 'TVFrontShine']) if(prop(name) != null) prop(name).color = color;
		if(!ClientPrefs.data.shaders) return;
		var settings = value == 'Blue' ? [[0., -40., 25., -35.], [-10., -25., 20., -30.], [-35., -20., 10., -20.], [-35., -20., 10., -25.], [-35., -55., 25., -30.]] :
			value == 'Red' ? [[35., -40., 25., -35.], [40., -30., 25., -30.], [30., -20., 10., -20.], [30., -20., 10., -25.], [-10., -55., 25., -30.]] :
			[[25., -55., 25., -35.], [35., -45., 20., -30.], [0., -20., 10., -20.], [0., -20., 10., -25.], [-20., -60., 25., -30.]];
		var names = ['wall', 'TVFront', 'fgWireBack', 'fgWireFront'];
		for(i in 0...names.length) if(prop(names[i]) != null) prop(names[i]).shader = new StageColorShader(settings[i]);
		for(character in [state.boyfriend, state.dad, state.gf]) if(character != null) character.shader = new StageColorShader(settings[4]);
	}
	public function beat(beat:Int):Void
	{
		if(mode != 'Red' || beat % 2 != 0 || prop('tvLights') == null || !ClientPrefs.data.flashing) return;
		for(name in ['warningScreen', 'tvLights'])
		{
			var sprite = prop(name);
			if(sprite == null) continue;
			FlxTween.cancelTweensOf(sprite); sprite.alpha = 1;
			if(redPulse) tweens.push(FlxTween.tween(sprite, {alpha: 0}, 0.5 / state.playbackRate));
		}
		redPulse = !redPulse;
	}
	function fadeHud(restore:Bool):Void
	{
		if(restore)
		{
			for(saved in hudAlpha) {FlxTween.cancelTweensOf(saved.sprite); saved.sprite.alpha = saved.alpha;}
			hudAlpha = [];
			if(prop('blackScreenVideo') != null) {FlxTween.cancelTweensOf(prop('blackScreenVideo')); prop('blackScreenVideo').alpha = 0;}
			return;
		}
		if(hudAlpha.length > 0) return;
		var sprites:Array<FlxSprite> = [state.healthBar, state.scoreTxt, state.iconP1, state.iconP2];
		if(state.healthBar != null && state.healthBar.bg != null) sprites.push(state.healthBar.bg);
		for(strum in state.opponentStrums.members) if(strum != null) sprites.push(strum);
		for(sprite in sprites) if(sprite != null)
		{
			hudAlpha.push({sprite: sprite, alpha: sprite.alpha});
			tweens.push(FlxTween.tween(sprite, {alpha: 0}, 3 / state.playbackRate, {ease: FlxEase.quadInOut}));
		}
		if(prop('blackScreenVideo') != null) tweens.push(FlxTween.tween(prop('blackScreenVideo'), {alpha: 1}, 3 / state.playbackRate, {ease: FlxEase.quadInOut}));
	}
	function schedule(time:Float, action:Void->Void):Void pending.push({time: time, action: action});
	function sound(key:String):Void
	{
		if(Paths.fileExists('sounds/' + key + '.ogg', SOUND)) FlxG.sound.play(Paths.sound(key));
	}
	#if flxanimate
	function atlas(image:String, labels:Array<String>):psychlua.ModchartAnimateSprite
	{
		if(!Paths.fileExists('images/' + image + '/Animation.json', TEXT)) return null;
		var sprite = new psychlua.ModchartAnimateSprite();
		Paths.loadAnimateAtlas(sprite, image);
		for(name in labels)
		{
			var label = sprite.anim.getFrameLabel(name);
			if(label == null) continue;
			sprite.addAnimationBySymbolIndices(name, sprite.anim.stageInstance.symbol.name, label.getFrameIndices(), 24, false);
			sprite.addOffset(name, 0, 0);
		}
		sprite.visible = false; state.add(sprite);
		return sprite;
	}
	function showWarning(label:String, suffix:Int, attack:Bool):Void
	{
		sound('sawblades/' + (attack ? 'attacks/attack-' : 'alerts/alert-') + suffix);
		if(warning != null) {warning.visible = true; warning.playAnim(label, true);}
	}
	#end
	function startSaw(data:Dynamic, time:Float):Void
	{
		var count = Format.field(data, 'num_sawblades', Format.field(data, 'quantity', 1));
		var amount = Std.int(Format.number(count, count == 'Double' ? 2 : count == 'Triple' ? 3 : 1));
		amount = Std.int(FlxMath.bound(amount, 1, 3));
		var interval = Conductor.crochet;
		if(time + interval * (amount == 3 ? 4 : 3) < Conductor.songPosition) return;
		if(dodgeText == null)
		{
			dodgeText = new FlxText(0, state.camHUD.height - 145, state.camHUD.width, 'SPACE: DODGE', 26);
			dodgeText.setFormat(Paths.font('hslice-vcr.ttf'), 26, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
			dodgeText.cameras = [state.camHUD]; state.add(dodgeText);
		}
		dodgeText.visible = true;
		#if flxanimate
		if(warning == null)
		{
			warning = atlas('saw_mechanic/warning', ['alert 1 beat 1', 'alert 1 beat 2', 'alert 1 attack', 'alert 2 beat 1', 'alert 2 beat 2', 'alert 2 attack 1', 'alert 2 attack 2']);
			if(warning != null) {warning.cameras = [state.camHUD]; warning.setPosition(state.camHUD.width / 2, state.camHUD.height / 2);}
		}
		if(saw == null)
		{
			saw = atlas('saw_mechanic/saw_assets', []);
			if(saw != null)
			{
				var symbol = saw.anim.stageInstance.symbol.name;
				saw.addAnimationBySymbolIndices('alert', symbol, [for(i in 0...19) i], 24, false); saw.addOffset('alert', 0, 0);
				saw.addAnimationBySymbolIndices('attack', symbol, [for(i in 19...39) i], 24, false); saw.addOffset('attack', 0, -300);
			}
		}
		var group = amount == 1 ? 1 : 2;
		showWarning('alert ' + group + ' beat 1', 1, false);
		schedule(time + interval, function() {
			showWarning('alert ' + group + ' beat 2', group, false);
			if(saw != null) {var point = state.dad.getGraphicMidpoint(); saw.setPosition(point.x - 100, point.y - 275); point.put(); saw.visible = true; saw.playAnim('alert', true);}
		});
		#end
		for(i in 0...amount)
		{
			var hit = time + interval * (amount == 3 ? 3 + i * 0.5 : 2 + i * 0.5);
			hitTimes.push(hit); dodged.push(false);
			schedule(hit, function() {
				#if flxanimate
				showWarning('alert ' + (amount == 1 ? '1 attack' : '2 attack ' + (i % 2 + 1)), i + 1, true);
				if(saw != null) saw.playAnim('attack', true);
				#end
				state.camGame.shake(0.007, 0.25 / state.playbackRate);
			});
		}
		pending.sort(function(a, b) return Reflect.compare(a.time, b.time));
	}
	function dodge():Void
	{
		if(nextAttack >= hitTimes.length || Math.abs(Conductor.songPosition - hitTimes[nextAttack]) > 180) return;
		dodged[nextAttack] = true;
		for(character in [state.boyfriend, state.gf]) if(character != null && character.hasAnimation('dodge')) {character.playAnim('dodge', true); character.specialAnim = true;}
	}
	public function update(elapsed:Float):Void
	{
		if(state.paused || state.isDead) return;
		if(obliterated != null) obliterated.update(elapsed);
		while(pending.length > 0 && pending[0].time <= Conductor.songPosition) pending.shift().action();
		if(FlxG.keys.justPressed.SPACE || (state.cpuControlled && nextAttack < hitTimes.length && Conductor.songPosition >= hitTimes[nextAttack])) dodge();
		while(nextAttack < hitTimes.length && Conductor.songPosition > hitTimes[nextAttack] + 180)
		{
			if(!dodged[nextAttack] && !state.cpuControlled && !state.practiceMode)
			{
				state.health -= 1;
				if(ClientPrefs.data.flashing) state.camGame.flash(0xFFFF0000, 0.3 / state.playbackRate);
				if(state.boyfriend.hasAnimation('sawHit-0')) {state.boyfriend.playAnim('sawHit-0', true); state.boyfriend.specialAnim = true;}
			}
			nextAttack++;
			if(nextAttack == hitTimes.length)
			{
				dodgeText.visible = false;
				#if flxanimate
				if(warning != null) warning.visible = false;
				if(saw != null) saw.visible = false;
				#end
			}
		}
		if(prop('tvLights') != null)
			for(name in ['tvShine', 'TVFrontShine']) if(prop(name) != null) prop(name).alpha = prop('tvLights').alpha;
	}
	public function destroy():Void
	{
		if(obliterated != null) {obliterated.destroy(); obliterated = null;}
		for(tween in tweens) tween.cancel(); tweens = []; pending = [];
		hudAlpha = []; hitTimes = []; dodged = [];
		#if VIDEOS_ALLOWED
		if(video != null) {video.destroy(); video = null; state.videoCutscene = null;}
		#end
		state = null;
	}
}

private class StageColorShader extends flixel.system.FlxAssets.FlxShader
{
	@:glFragmentSource('
		#pragma header
		uniform float hueAdjust;
		uniform float saturationAdjust;
		uniform float contrastAdjust;
		uniform float brightnessAdjust;
		void main() {
			vec4 pixel = flixel_texture2D(bitmap, openfl_TextureCoordv);
			if(pixel.a == 0.0) {gl_FragColor = pixel; return;}
			vec3 rgb = pixel.rgb / pixel.a;
			float c = cos(hueAdjust), s = sin(hueAdjust);
			vec3 red = vec3(.299 + .701*c - .299*s, .587 - .587*c - .587*s, .114 - .114*c + .886*s);
			vec3 green = vec3(.299 - .299*c + .143*s, .587 + .413*c + .140*s, .114 - .114*c - .283*s);
			vec3 blue = vec3(.299 - .299*c - .701*s, .587 - .587*c + .587*s, .114 + .886*c + .114*s);
			rgb = vec3(dot(red, rgb), dot(green, rgb), dot(blue, rgb));
			float gray = dot(rgb, vec3(.2126, .7152, .0722));
			rgb = mix(vec3(gray), rgb, saturationAdjust);
			rgb = (rgb - .5) * contrastAdjust + .5 + brightnessAdjust;
			gl_FragColor = vec4(clamp(rgb, 0.0, 1.0) * pixel.a, pixel.a);
		}')
	public function new(settings:Array<Float>)
	{
		super();
		hueAdjust.value = [settings[0] * Math.PI / 180];
		saturationAdjust.value = [1 + settings[1] * (settings[1] > 0 ? 3 : 1) / 100];
		var contrast = 1 + settings[2] / 100;
		if(contrast > 1) contrast = 1 + (0.00852259 * Math.exp(4.76454 * (contrast - 1)) * 1.01 - 0.0086078159) * 10;
		contrastAdjust.value = [contrast]; brightnessAdjust.value = [settings[3] / 255];
	}
}
