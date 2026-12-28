package objects;

import backend.animation.PsychAnimationController;

import flixel.util.FlxSort;
import flixel.util.FlxDestroyUtil;

import openfl.utils.AssetType;
import openfl.utils.Assets;
import haxe.Json;

import backend.Song;
import states.stages.objects.TankmenBG;

typedef CharacterFile = {
	var animations:Array<AnimArray>;
	var image:String;
	var scale:Float;
	var sing_duration:Float;
	var healthicon:String;

	var position:Array<Float>;
	var camera_position:Array<Float>;

	var flip_x:Bool;
	var no_antialiasing:Bool;
	var healthbar_colors:Array<Int>;
	var vocals_file:String;
	@:optional var _editor_isPlayer:Null<Bool>;
}

typedef AnimArray = {
	var anim:String;
	var name:String;
	var fps:Int;
	var loop:Bool;
	var indices:Array<Int>;
	var offsets:Array<Int>;
	@:optional var assetPath:String;
	@:optional var animType:String;
	@:optional var renderType:String;
	@:optional var flipX:Bool;
	@:optional var flipY:Bool;
}

class Character extends FlxSprite
{
	/**
	 * In case a character is missing, it will use this on its place
	**/
	public static final DEFAULT_CHARACTER:String = 'bf';

	public var animOffsets:Map<String, Array<Dynamic>>;
	public var debugMode:Bool = false;
	public var extraData:Map<String, Dynamic> = new Map<String, Dynamic>();

	public var isPlayer:Bool = false;
	public var curCharacter:String = DEFAULT_CHARACTER;
	public var loadedMod:String = '';

	public var holdTimer:Float = 0;
	public var heyTimer:Float = 0;
	public var specialAnim:Bool = false;
	public var animationNotes:Array<Dynamic> = [];
	public var stunned:Bool = false;
	public var singDuration:Float = 4; //Multiplier of how long a character holds the sing pose
	public var idleSuffix:String = '';
	public var danceIdle:Bool = false; //Character use "danceLeft" and "danceRight" instead of "idle"
	public var skipDance:Bool = false;

	public var healthIcon:String = 'face';
	public var animationsArray:Array<AnimArray> = [];

	public var positionArray:Array<Float> = [0, 0];
	public var cameraPosition:Array<Float> = [0, 0];
	public var healthColorArray:Array<Int> = [255, 0, 0];

	public var missingCharacter:Bool = false;
	public var missingText:FlxText;
	public var hasMissAnimations:Bool = false;
	public var vocalsFile:String = '';

	//Used on Character Editor
	public var imageFile:String = '';
	public var jsonScale:Float = 1;
	public var noAntialiasing:Bool = false;
	public var originalFlipX:Bool = false;
	public var editorIsPlayer:Null<Bool> = null;
	public var isVSlice:Bool = false;
	public var positioningWidth:Float = 0;
	public var positioningHeight:Float = 0;
	public var vsliceCameraOrigin:Array<Float> = null;

	public function new(x:Float, y:Float, ?character:String = 'bf', ?isPlayer:Bool = false, previewOnly:Bool = false)
	{
		super(x, y);

		animation = new PsychAnimationController(this);

		animOffsets = new Map<String, Array<Dynamic>>();
		this.isPlayer = isPlayer;
		changeCharacter(character);
		
		switch(curCharacter)
		{
			case 'pico-speaker':
				skipDance = true;
				if(!previewOnly && (PlayState.instance == null || !PlayState.instance.stageFreeplayMode)) loadMappedAnims();
				playAnim("shoot1");
			case 'pico-blazin', 'darnell-blazin':
				skipDance = true;
		}
	}

	public function changeCharacter(character:String)
	{
		vsliceCameraOrigin = null;
		loadedMod = Mods.currentModDirectory;
		missingCharacter = false;
		missingText = FlxDestroyUtil.destroy(missingText);
		animationsArray = [];
		animOffsets = [];
		curCharacter = character;
		var characterPath:String = 'characters/$character.json';

		var path:String = Paths.getPath(characterPath, TEXT);
		var vslice:Dynamic = null;
		try {vslice = backend.VSliceMods.character(character);} catch(e:Dynamic) {trace(e);}
		#if MODS_ALLOWED
		if (vslice == null && !FileSystem.exists(path))
		#else
		if (!Assets.exists(path))
		#end
		{
			path = Paths.getSharedPath('characters/' + DEFAULT_CHARACTER + '.json'); //If a character couldn't be found, change him to BF just to prevent a crash
			missingCharacter = true;
			missingText = new FlxText(0, 0, 300, 'ERROR:\n$character.json', 16);
			missingText.alignment = CENTER;
		}

		try
		{
			var skin=backend.CharacterSkins.selected(character,path);
			if(skin!=null)loadCharacterFile(skin);
			else if(vslice != null) loadCharacterFile(vslice);
			else
			{
			#if MODS_ALLOWED
			loadCharacterFile(Json.parse(File.getContent(path)));
			#else
			loadCharacterFile(Json.parse(Assets.getText(path)));
			#end
			}
		}
		catch(e:Dynamic)
		{
			trace('Error loading character file of "$character": $e');
		}

		skipDance = false;
		hasMissAnimations = hasAnimation('singLEFTmiss') || hasAnimation('singDOWNmiss') || hasAnimation('singUPmiss') || hasAnimation('singRIGHTmiss');
		recalculateDanceIdle();
		dance();
		refreshAtlasBounds();
		positioningWidth = frameWidth;
		positioningHeight = frameHeight;
		if(battlefield!=null) placeOnBattlefield(battlefield,battlefieldHeight);
	}

	public function refreshAtlasBounds():Void
	{
		#if flxanimate
		if(isVSlice && isAnimateAtlas && !isAnimationNull())
		{
			atlasBounds = atlas.measureAnimationBounds();
			atlasOrigins.set(atlas, atlasBounds);
			frameWidth = Math.ceil(atlasBounds.width);
			frameHeight = Math.ceil(atlasBounds.height);
			updateHitbox();
			var animOffset = animOffsets.get(getAnimationName());
			if(animOffset != null) offset.set(animOffset[0], animOffset[1]);
		}
		#end
	}

	public function loadCharacterFile(json:Dynamic)
	{
		json = normalizeCharacterFile(json, curCharacter);
		animOffsets = [];
		animation.destroyAnimations();
		_lastPlayedAnimation = '';
		#if flxanimate
		destroyAtlases();
		#end
		isVSlice = json.vslice == true;
		isAnimateAtlas = false;

		#if flxanimate
		var animToFind:String = Paths.getPath('images/' + json.image + '/Animation.json', TEXT);
		if (#if MODS_ALLOWED FileSystem.exists(animToFind) || #end Assets.exists(animToFind))
			isAnimateAtlas = true;
		#end

		scale.set(1, 1);
		updateHitbox();

		if(!isAnimateAtlas)
		{
			frames = json.render_type == 'packer' ? Paths.getPackerAtlas(json.image) : Paths.getMultiAtlas(json.image.split(','));
		}
		#if flxanimate
		else
		{
			var paths:Array<String> = json.atlas_paths != null ? cast json.atlas_paths : [json.image];
			for(path in paths)
			{
				var part = new FlxAnimate();
				part.showPivot = false;
				Paths.loadAnimateAtlas(part, path);
				// Render imported limbs directly: the legacy bitmap-mask cache clips
				// modern V-Slice exports when masks and artwork have different bounds.
				if(isVSlice) part.anim.metadata.skipFilters = true;
				// Each atlas owns its transform points; switching atlases must not alias the character's points.
				part.origin = FlxPoint.get();
				characterAtlases.set(path, part);
			}
			atlas = characterAtlases.get(json.image);
		}
		#end

		imageFile = json.image;
		jsonScale = json.scale;
		if(json.scale != 1) {
			scale.set(jsonScale, jsonScale);
			updateHitbox();
		}

		// positioning
		positionArray = json.position;
		cameraPosition = json.camera_position;

		// data
		healthIcon = json.healthicon;
		singDuration = json.sing_duration;
		flipX = (json.flip_x != isPlayer);
		healthColorArray = (json.healthbar_colors != null && json.healthbar_colors.length > 2) ? json.healthbar_colors : [161, 161, 161];
		vocalsFile = json.vocals_file != null ? json.vocals_file : '';
		originalFlipX = (json.flip_x == true);
		editorIsPlayer = json._editor_isPlayer;
		if(isVSlice) danceEveryNumBeats = Std.int(Math.max(1, backend.vslice.Format.number(json.danceEvery, 1)));

		// antialiasing
		noAntialiasing = (json.no_antialiasing == true);
		antialiasing = ClientPrefs.data.antialiasing ? !noAntialiasing : false;

		// animations
		animationsArray = json.animations;
		#if flxanimate
		var atlasInitialAnimations:Map<FlxAnimate, String> = [];
		#end
		if(animationsArray != null && animationsArray.length > 0) {
			for (anim in animationsArray) {
				var animAnim:String = '' + anim.anim;
				var animName:String = '' + anim.name;
				var animFps:Int = anim.fps;
				var animLoop:Bool = !!anim.loop; //Bruh
				var animIndices:Array<Int> = anim.indices;

				if(!isAnimateAtlas)
				{
					if(animIndices != null && animIndices.length > 0)
						animation.addByIndices(animAnim, animName, animIndices, "", animFps, animLoop);
					else
						animation.addByPrefix(animAnim, animName, animFps, animLoop);
					if(!animation.exists(animAnim)) continue;
					animation.getByName(animAnim).flipX = anim.flipX == true;
					animation.getByName(animAnim).flipY = anim.flipY == true;
				}
				#if flxanimate
				else
				{
					var asset = anim.assetPath != null ? anim.assetPath : json.image;
					var target = characterAtlases.get(asset);
					if(target == null) throw 'Missing atlas for animation $animAnim: $asset';
					if(anim.animType == 'framelabel')
					{
						var label = target.anim.getFrameLabel(animName);
						if(label == null)
							for(candidate in target.anim.getFrameLabels())
								if(candidate.name != null && candidate.name.trim() == animName.trim()) {label = candidate; break;}
						// Some exports keep the logical animation name as the actual timeline tag.
						if(label == null && isVSlice) label = target.anim.getFrameLabel(animAnim);
						if(label == null)
						{
							trace('Skipping missing frame label "$animName" in $asset ($animAnim)');
							continue;
						}
						var frames = label.getFrameIndices();
						if(animIndices != null && animIndices.length > 0)
						{
							var selected:Array<Int> = [];
							for(index in animIndices)
							{
								if(index < 0 || index >= frames.length) throw 'Invalid frame index $index for $animAnim in $asset';
								selected.push(frames[index]);
							}
							frames = selected;
						}
						target.addAnimationBySymbolIndices(animAnim, target.anim.stageInstance.symbol.name, frames, animFps, animLoop);
					}
					else if(animIndices != null && animIndices.length > 0)
						target.addAnimationBySymbolIndices(animAnim, animName, animIndices, animFps, animLoop);
					else
						target.anim.addBySymbol(animAnim, animName, animFps, animLoop);
					animationAtlases.set(animAnim, target);
					if(!atlasInitialAnimations.exists(target)) atlasInitialAnimations.set(target, animAnim);
				}
				#end

				if(anim.offsets != null && anim.offsets.length > 1) addOffset(anim.anim, anim.offsets[0], anim.offsets[1]);
				else addOffset(anim.anim, 0, 0);
			}
		}
		#if flxanimate
		if(isAnimateAtlas)
		{
			// Label lookup uses the stage timeline, so do not select a generated
			// animation until every label from that atlas has been registered.
			if(isVSlice) for(target => name in atlasInitialAnimations)
			{
				target.anim.play(name, true);
				target.update(0);
				atlasOrigins.set(target, target.measureAnimationBounds());
			}
			copyAtlasValues();
		}
		#end
		#if flxanimate
		if(isVSlice && isAnimateAtlas) characterParts = backend.vslice.CharacterParts.create(curCharacter, [for(part in characterAtlases) part]);
		#end
		var initial:String = json.startingAnimation;
		if(initial == null || !hasAnimation(initial)) initial = hasAnimation('idle') ? 'idle' : hasAnimation('danceRight') ? 'danceRight' : null;
		if(initial == null && animationsArray != null)
			for(anim in animationsArray) if(hasAnimation(anim.anim)) {initial = anim.anim; break;}
		if(initial != null) playAnim(initial, true);
		//trace('Loaded file to character ' + curCharacter);
	}

	/** Fever uses `file` for its atlas and reverses Psych's animation name/prefix fields. */
	public static function normalizeCharacterFile(json:Dynamic, character:String):Dynamic
	{
		json = backend.KadeMods.character(json, character);
		if(json == null || json.image != null || !Std.isOfType(json.file, String)) return json;
		var converted:Array<Dynamic> = [];
		if(json.animations != null)
			for(anim in (cast json.animations:Array<Dynamic>))
				converted.push({anim: anim.name, name: anim.anim, fps: anim.fps == null ? 24 : anim.fps,
					loop: anim.loop == true, indices: anim.indices, offsets: anim.offsets});
		var color:String = json.color == null ? '50a5eb' : Std.string(json.color);
		color = color.replace('#', '');
		var rgb = Std.parseInt('0x' + color);
		if(rgb == null) rgb = 0x50a5eb;
		return {
			image: 'characters/' + json.file,
			scale: json.scale == null ? 1.0 : json.scale,
			animations: converted,
			position: [0, 0], camera_position: [0, 0],
			sing_duration: 4, healthicon: json.icon == null ? character : json.icon,
			flip_x: json.facingLeft == true,
			no_antialiasing: json.noAntialiasing == true,
			healthbar_colors: [(rgb >> 16) & 255, (rgb >> 8) & 255, rgb & 255],
			vocals_file: '', startingAnimation: json.isDeathAnim == true ? 'firstDeath' : null,
			_editor_isPlayer: json._editor_isPlayer
		};
	}

	override function update(elapsed:Float)
	{
		if(isAnimateAtlas) atlas.update(elapsed);

		if(debugMode || (!isAnimateAtlas && animation.curAnim == null) || (isAnimateAtlas && (atlas.anim.curInstance == null || atlas.anim.curSymbol == null)))
		{
			super.update(elapsed);
			return;
		}

		if(heyTimer > 0)
		{
			var rate:Float = (PlayState.instance != null ? PlayState.instance.playbackRate : 1.0);
			heyTimer -= elapsed * rate;
			if(heyTimer <= 0)
			{
				var anim:String = getAnimationName();
				if(specialAnim && (anim == 'hey' || anim == 'cheer'))
				{
					specialAnim = false;
					dance();
				}
				heyTimer = 0;
			}
		}
		else if(specialAnim && isAnimationFinished())
		{
			specialAnim = false;
			dance();
		}
		else if (getAnimationName().endsWith('miss') && isAnimationFinished())
		{
			dance();
			finishAnimation();
		}

		switch(curCharacter)
		{
			case 'pico-speaker':
				if(animationNotes.length > 0 && Conductor.songPosition > animationNotes[0][0])
				{
					var noteData:Int = 1;
					if(animationNotes[0][1] > 2) noteData = 3;

					noteData += FlxG.random.int(0, 1);
					playAnim('shoot' + noteData, true);
					animationNotes.shift();
				}
				if(isAnimationFinished()) playAnim(getAnimationName(), false, false, animation.curAnim.frames.length - 3);
		}

		if (getAnimationName().startsWith('sing')) holdTimer += elapsed;
		else if(isPlayer) holdTimer = 0;

		if (!isPlayer && holdTimer >= Conductor.stepCrochet * (0.0011 #if FLX_PITCH / (FlxG.sound.music != null ? FlxG.sound.music.pitch : 1) #end) * singDuration)
		{
			dance();
			holdTimer = 0;
		}

		var name:String = getAnimationName();
		if(isAnimationFinished() && hasAnimation('$name-loop'))
			playAnim('$name-loop');
		else if(isVSlice && isAnimationFinished() && !name.endsWith('-hold') && hasAnimation('$name-hold'))
			playAnim('$name-hold');

		super.update(elapsed);
	}

	inline public function isAnimationNull():Bool
	{
		return !isAnimateAtlas ? (animation.curAnim == null) : (atlas.anim.curInstance == null || atlas.anim.curSymbol == null);
	}

	var _lastPlayedAnimation:String;
	inline public function getAnimationName():String
	{
		return _lastPlayedAnimation;
	}

	public function isAnimationFinished():Bool
	{
		if(isAnimationNull()) return false;
		return !isAnimateAtlas ? animation.curAnim.finished : atlas.anim.finished;
	}

	public function finishAnimation():Void
	{
		if(isAnimationNull()) return;

		if(!isAnimateAtlas) animation.curAnim.finish();
		else atlas.anim.curFrame = atlas.anim.length - 1;
	}

	public function hasAnimation(anim:String):Bool
	{
		return animOffsets.exists(anim);
	}

	public var animPaused(get, set):Bool;
	private function get_animPaused():Bool
	{
		if(isAnimationNull()) return false;
		return !isAnimateAtlas ? animation.curAnim.paused : atlas.anim.isPlaying;
	}
	private function set_animPaused(value:Bool):Bool
	{
		if(isAnimationNull()) return value;
		if(!isAnimateAtlas) animation.curAnim.paused = value;
		else
		{
			if(value) atlas.pauseAnimation();
			else atlas.resumeAnimation();
		}

		return value;
	}

	public var danced:Bool = false;

	/**
	 * FOR GF DANCING SHIT
	 */
	public function dance()
	{
		if (!debugMode && !skipDance && !specialAnim)
		{
			if(danceIdle)
			{
				danced = !danced;

				if (danced)
					playAnim('danceRight' + idleSuffix);
				else
					playAnim('danceLeft' + idleSuffix);
			}
			else if(hasAnimation('idle' + idleSuffix))
				playAnim('idle' + idleSuffix);
		}
	}

	public function playAnim(AnimName:String, Force:Bool = false, Reversed:Bool = false, Frame:Int = 0):Void
	{
		specialAnim = false;
		if(!isAnimateAtlas)
		{
			animation.play(AnimName, Force, Reversed, Frame);
		}
		else
		{
			#if flxanimate
			var target = animationAtlases.get(AnimName);
			if(isVSlice && target == null) return;
			if(target != null) atlas = target;
			#end
			atlas.anim.play(AnimName, Force, Reversed, Frame);
			atlas.update(0);
		}
		_lastPlayedAnimation = AnimName;

		if (hasAnimation(AnimName))
		{
			var daOffset = animOffsets.get(AnimName);
			offset.set(daOffset[0], daOffset[1]);
		}
		//else offset.set(0, 0);

		if (curCharacter.startsWith('gf-') || curCharacter == 'gf')
		{
			if (AnimName == 'singLEFT')
				danced = true;

			else if (AnimName == 'singRIGHT')
				danced = false;

			if (AnimName == 'singUP' || AnimName == 'singDOWN')
				danced = !danced;
		}
	}

	function loadMappedAnims():Void
	{
		try
		{
			var songData:SwagSong = Song.getChart('picospeaker', Paths.formatToSongPath(Song.loadedSongName));
			if(songData != null)
				for (section in songData.notes)
					for (songNotes in section.sectionNotes)
						animationNotes.push(songNotes);

			TankmenBG.animationNotes = animationNotes;
			animationNotes.sort(sortAnims);
		}
		catch(e:Dynamic) {}
	}

	function sortAnims(Obj1:Array<Dynamic>, Obj2:Array<Dynamic>):Int
	{
		return FlxSort.byValues(FlxSort.ASCENDING, Obj1[0], Obj2[0]);
	}

	public var danceEveryNumBeats:Int = 2;
	private var settingCharacterUp:Bool = true;
	public function recalculateDanceIdle() {
		var lastDanceIdle:Bool = danceIdle;
		danceIdle = (hasAnimation('danceLeft' + idleSuffix) && hasAnimation('danceRight' + idleSuffix));

		if(settingCharacterUp)
		{
			danceEveryNumBeats = (danceIdle ? 1 : 2);
		}
		else if(lastDanceIdle != danceIdle)
		{
			var calc:Float = danceEveryNumBeats;
			if(danceIdle)
				calc /= 2;
			else
				calc *= 2;

			danceEveryNumBeats = Math.round(Math.max(calc, 1));
		}
		settingCharacterUp = false;
	}

	public function addOffset(name:String, x:Float = 0, y:Float = 0)
	{
		animOffsets[name] = [x, y];
	}

	public function quickAnimAdd(name:String, anim:String)
	{
		animation.addByPrefix(name, anim, 24, false);
	}

	// Battlefield actors are billboards in the same projection as the map.
	public var battlefieldDepth:Float = 0;
	var battlefield:objects.BattlefieldTerrain;
	var footX:Float;
	var footY:Float;
	var mapScale:Float;
	var battlefieldHeight:Float;
	var mapMask:objects.BattlefieldTerrain.BattlefieldMask;
	public var battlefieldBounds(default,null):flixel.math.FlxRect;
	public var battlefieldScroll(default,null):Float = 1;
	var floorAtX = Math.NaN;
	var floorAtDepth = Math.NaN;
	var floorHeight:Float;

	public function placeOnBattlefield(map:objects.BattlefieldTerrain, targetHeight:Float)
	{
		battlefield = map;
		floorAtX = Math.NaN;
		if(map == null) {battlefieldBounds=null; mapMask=null; return;}
		if(mapMask==null) mapMask=new objects.BattlefieldTerrain.BattlefieldMask();
		battlefieldHeight=targetHeight;
		if(battlefieldBounds==null) battlefieldBounds=new flixel.math.FlxRect();
		// Capture the resting pose once. Singing offsets must still move the artwork
		// relative to these feet, rather than moving its contact point each frame.
		var fw:Float = frameWidth, fh:Float = frameHeight;
		var left:Float = 0, top:Float = 0;
		#if flxanimate
		if(isAnimateAtlas && !isVSlice && !isAnimationNull())
		{
			var bounds=atlas.measureAnimationBounds();
			if(bounds!=null && bounds.height>0) {left=bounds.x; top=bounds.y; fw=bounds.width; fh=bounds.height;}
		}
		#end
		if(frame != null && frame.frame != null && !isAnimateAtlas)
		{
			fw=frame.frame.width; fh=frame.frame.height;
			left=flipX ? frameWidth-frame.offset.x-fw : frame.offset.x;
			top=frame.offset.y;
		}
		mapScale=targetHeight/Math.max(1,fh*scale.y);
		footX=origin.x-offset.x+(left+fw/2-origin.x)*scale.x;
		footY=origin.y-offset.y+(top+fh-origin.y)*scale.y;
	}

	public override function draw()
	{
		if(battlefield == null && battlefieldDepth == 0) { drawCharacter(); return; }
		var ratio = objects.BattlefieldTerrain.depthScale(battlefieldDepth);
		var px = x, py = y, sx = scale.x, sy = scale.y;
		var scrollX = scrollFactor.x, scrollY = scrollFactor.y;
		x += (ratio-1)*(x-offset.x+origin.x-objects.BattlefieldTerrain.CENTER_X);
		y += (ratio-1)*(y-offset.y+origin.y-objects.BattlefieldTerrain.HORIZON);
		if(battlefield != null)
		{
			var anchor=px-positionArray[0];
			if(anchor!=floorAtX || battlefieldDepth!=floorAtDepth)
			{
				floorHeight=battlefield.floorY((anchor-objects.BattlefieldTerrain.CENTER_X)/0.68,
					objects.BattlefieldTerrain.ACTOR_DISTANCE+battlefieldDepth);
				floorAtX=anchor; floorAtDepth=battlefieldDepth;
			}
			var factor=mapScale*ratio;
			x=objects.BattlefieldTerrain.CENTER_X+(anchor-objects.BattlefieldTerrain.CENTER_X)*ratio
				-footX*factor+(origin.x-offset.x)*(factor-1);
			y=objects.BattlefieldTerrain.HORIZON+(floorHeight+py-positionArray[1]-objects.BattlefieldTerrain.HORIZON)*ratio
				-footY*factor+(origin.y-offset.y)*(factor-1);
			scale.set(sx*factor,sy*factor);
			for(cam in cameras) if(cam.visible) battlefield.drawContactShadow(cam,anchor,floorHeight,ratio,Math.min(160,Math.max(45,frameWidth*sx*mapScale*0.32)));
			battlefieldBounds.set(x-offset.x+origin.x*(1-scale.x),y-offset.y+origin.y*(1-scale.y),frameWidth*scale.x,frameHeight*scale.y);
			battlefieldScroll=ratio;
		}
		else scale.set(sx*ratio,sy*ratio);
		if(battlefield!=null) scrollFactor.set(ratio,ratio); else scrollFactor.set(scrollX*ratio,scrollY*ratio);
		drawCharacter();
		if(battlefield!=null) for(cam in cameras) battlefield.drawForeground(cam,battlefieldBounds,ratio,mapMask);
		setPosition(px,py);
		scale.set(sx,sy);
		scrollFactor.set(scrollX,scrollY);
	}

	// Atlas support
	// special thanks ne_eo for the references, you're the goat!!
	@:allow(states.editors.CharacterEditorState)
	public var isAnimateAtlas(default, null):Bool = false;
	#if flxanimate
	public var atlas:FlxAnimate;
	var characterAtlases:Map<String, FlxAnimate> = [];
	var animationAtlases:Map<String, FlxAnimate> = [];
	var atlasBounds:openfl.geom.Rectangle;
	var characterParts:backend.vslice.CharacterParts;
	var atlasOrigins:Map<FlxAnimate, openfl.geom.Rectangle> = [];
	public function getAtlasGraphics():Array<flixel.graphics.FlxGraphic>
	{
		var result:Array<flixel.graphics.FlxGraphic> = [];
		for(part in characterAtlases)
			if(part.frames != null)
				for(frame in part.frames.frames)
					if(frame.parent != null && !result.contains(frame.parent)) result.push(frame.parent);
		if(characterParts != null) for(graphic in characterParts.graphics()) if(!result.contains(graphic)) result.push(graphic);
		return result;
	}
	function drawCharacter()
	{
		var lastAlpha:Float = alpha;
		var lastColor:FlxColor = color;
		if(missingCharacter)
		{
			alpha *= 0.6;
			color = FlxColor.BLACK;
		}

		if(isAnimateAtlas)
		{
			if(atlas.anim.curInstance != null)
			{
				copyAtlasValues();
				if(characterParts != null) characterParts.synchronize(getAnimationName(), Conductor.songPosition);
				atlas.draw();
				alpha = lastAlpha;
				color = lastColor;
				if(missingCharacter && visible)
				{
					missingText.x = getMidpoint().x - 150;
					missingText.y = getMidpoint().y - 10;
					missingText.draw();
				}
			}
			return;
		}
		var drawOffsetX = offset.x, drawOffsetY = offset.y;
		var stagePositioned = isVSlice || vsliceCameraOrigin != null;
		if(stagePositioned) offset.set(drawOffsetX * (isVSlice ? scale.x : 1) + origin.x * (1 - scale.x), drawOffsetY * (isVSlice ? scale.y : 1) + origin.y * (1 - scale.y));
		super.draw();
		if(stagePositioned) offset.set(drawOffsetX, drawOffsetY);
		if(missingCharacter && visible)
		{
			alpha = lastAlpha;
			color = lastColor;
			missingText.x = getMidpoint().x - 150;
			missingText.y = getMidpoint().y - 10;
			missingText.draw();
		}
	}

	public function copyAtlasValues()
	{
		@:privateAccess
		{
			atlas.cameras = cameras;
			atlas.scrollFactor.copyFrom(scrollFactor);
			atlas.scale.copyFrom(scale);
			atlas.offset.copyFrom(offset);
			atlas.origin.copyFrom(origin);
			atlas.x = x;
			atlas.y = y;
			atlas.angle = angle;
			atlas.alpha = alpha;
			atlas.visible = visible;
			atlas.flipX = flipX;
			atlas.flipY = flipY;
			if(isVSlice && atlasBounds != null)
			{
				atlas.origin.set(0, 0);
				atlas.width = frameWidth;
				atlas.height = frameHeight;
				// Separate exports have separate registration points. Keep the stage anchor
				// stable while retaining the authored motion within each atlas.
				var bounds = atlasOrigins.get(atlas);
				if(bounds == null) bounds = atlasBounds;
				atlas.x -= (flipX ? frameWidth - bounds.right : bounds.x) * scale.x;
				atlas.y -= (flipY ? frameHeight - bounds.bottom : bounds.y) * scale.y;
				atlas.offset.set(offset.x * scale.x, offset.y * scale.y);
			}
			atlas.shader = shader;
			atlas.antialiasing = antialiasing;
			atlas.colorTransform = colorTransform;
			atlas.color = color;
		}
	}

	public override function destroy()
	{
		destroyAtlases();
		super.destroy();
	}

	function destroyAtlases():Void
	{
		if(characterParts != null) {characterParts.destroy(); characterParts = null;}
		var managed = false;
		for(part in characterAtlases)
		{
			if(part == atlas) managed = true;
			part.destroy();
		}
		if(!managed) atlas = FlxDestroyUtil.destroy(atlas);
		atlas = null;
		characterAtlases.clear();
		animationAtlases.clear();
		atlasOrigins.clear();
		atlasBounds = null;
	}
	#else
	inline function drawCharacter() super.draw();
	#end
}
