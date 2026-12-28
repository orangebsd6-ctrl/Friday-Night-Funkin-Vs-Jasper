package states.editors;

import backend.PlayerRoster;
import backend.PlayerRoster.PlayerEntry;
import backend.vslice.Format;
import objects.Character;
import states.editors.content.Prompt;

class PlayerEditorState extends MusicBeatState
{
	var entry:PlayerEntry;
	var document:Dynamic;
	var preview:Character;
	var previewCamera:FlxCamera;
	var status:FlxText;
	var animationList:PsychUIDropDownMenu;
	var idInput:PsychUIInputText;
	var nameInput:PsychUIInputText;
	var imageInput:PsychUIInputText;
	var iconInput:PsychUIInputText;
	var scaleInput:PsychUIInputText;
	var animName:PsychUIInputText;
	var animPrefix:PsychUIInputText;
	var animAsset:PsychUIInputText;
	var animFrames:PsychUIInputText;
	var animFPS:PsychUIInputText;
	var offsetX:PsychUIInputText;
	var offsetY:PsychUIInputText;
	var loop:PsychUICheckBox;
	var flip:PsychUICheckBox;
	var pixel:PsychUICheckBox;
	var animType:PsychUIDropDownMenu;
	var selected:Int = 0;
	var dirty:Bool = false;
	var loadingFields:Bool = true;
	var editingNew:Bool = false;
	var fileDialog:lime.ui.FileDialog;

	public function new(entry:PlayerEntry = null) {this.entry = entry; super();}
	override function create()
	{
		initPsychCamera();
		add(new backend.ui.FunkinMenuBackdrop('Player Editor',0xFF9271FD));
		add(new FlxSprite(12,96).makeGraphic(232,468,0xBB000000));
		add(new FlxSprite(FlxG.width-398,90).makeGraphic(382,510,0xBB000000));
		FlxG.mouse.visible = true;
		if(entry == null || entry.key == '') entry = PlayerRoster.get('/bf');
		document = PlayerRoster.data(entry);
		
		label(24, 78, 'Edit sprites, animations and offsets. Save a playable copy to your roster.', 16);
		previewCamera = new FlxCamera(260, 106, Std.int(FlxG.width - 664), 458);
		previewCamera.bgColor = 0xFF202943;
		previewCamera.zoom = 0.7;
		FlxG.cameras.add(previewCamera, false);
		preview = PlayerRoster.inMod(entry.mod, () -> new Character(0, 0, entry.character, true, true));
		preview.debugMode = true;
		preview.cameras = [previewCamera]; add(preview);

		idInput = input(24, 122, 208, 'Player ID', entry.mod == 'player-characters' ? entry.character : 'custom-' + entry.character.toLowerCase());
		nameInput = input(24, 178, 208, 'Display name', entry.name);
		imageInput = input(24, 234, 208, 'Sprite / atlas path', document.image);
		iconInput = input(24, 290, 208, 'Health icon', document.healthicon);
		scaleInput = input(24, 346, 90, 'Scale', Std.string(document.scale));
		flip = new PsychUICheckBox(24, 394, 'Flip sprite', 180, () -> dirty = true); flip.checked = document.flip_x; add(flip);
		pixel = new PsychUICheckBox(24, 426, 'Pixel art', 180, () -> dirty = true); pixel.checked = document.no_antialiasing; add(pixel);
		#if MODS_ALLOWED
		button(24, 474, 'Import PNG + atlas', importSprite, 208);
		#end
		button(24, 514, 'Apply sprite settings', applySprite, 208);

		var x = FlxG.width - 378;
		label(x, 100, 'ANIMATIONS', 20);
		animationList = new PsychUIDropDownMenu(x, 134, [], function(index, _) {selected = index; showAnimation();}, 330);
		add(animationList);
		animName = input(x, 190, 150, 'Animation name', '');
		animFPS = input(x + 180, 190, 110, 'FPS', '24');
		animPrefix = input(x, 246, 330, 'Frame prefix / label / symbol', '');
		animFrames = input(x, 302, 330, 'Frame indices (blank = all)', '');
		animAsset = input(x, 358, 330, 'Alternate atlas (optional)', '');
		label(x, 394, 'Animate type', 14);
		animType = new PsychUIDropDownMenu(x, 414, ['framelabel', 'symbol'], function(_, _) dirty = true, 140); add(animType);
		loop = new PsychUICheckBox(x + 190, 414, 'Loop', 100, () -> dirty = true); add(loop);
		offsetX = input(x, 468, 130, 'Offset X', '0');
		offsetY = input(x + 180, 468, 130, 'Offset Y', '0');
		button(x, 516, 'Apply animation', applyAnimation, 160);
		button(x + 174, 516, 'Remove animation', removeAnimation, 160);
		button(x, 554, 'New animation', newAnimation, 160);
		button(x + 174, 554, 'Replay', replay, 160);
		label(270, 578, 'W/S: animation   Space: replay\nArrows: offsets   Shift: 10px\nQ/E: zoom   A/D: step frame', 15);
		status = label(24, FlxG.height - 89, '', 14, FlxG.width - 48);
		button(24, FlxG.height - 40, 'Back', leave, 120);
		#if MODS_ALLOWED
		button(FlxG.width - 222, FlxG.height - 40, 'Save player', save, 190);
		#else
		label(FlxG.width - 222, FlxG.height - 36, 'Preview only', 18);
		#end
		refreshList(); showAnimation();
		loadingFields = false;
		dirty = false;
		super.create();
	}
	function label(x:Float, y:Float, value:String, size:Int, width:Float = 0):FlxText
	{
		var text = new FlxText(x, y, width, value, size); text.setFormat(Paths.font('vcr.ttf'), size, FlxColor.WHITE); add(text); return text;
	}
	function input(x:Float, y:Float, width:Int, caption:String, value:String):PsychUIInputText
	{
		label(x, y - 21, caption, 14);
		var field = new PsychUIInputText(x, y, width, value, 14);
		field.onChange = function(_, _) {if(!loadingFields) dirty = true;}; add(field); return field;
	}
	function button(x:Float, y:Float, text:String, callback:Void->Void, width:Int):Void
		add(backend.ui.FunkinMenuBackdrop.button(x, y, text, callback, width, 27));
	function refreshList():Void
	{
		animationList.list = [for(anim in Format.list(document.animations)) Std.string(anim.anim)];
		selected = Std.int(FlxMath.bound(selected, 0, animationList.list.length - 1));
		animationList.selectedIndex = selected;
	}
	function showAnimation():Void
	{
		var animations = Format.list(document.animations);
		if(selected < 0 || selected >= animations.length) return;
		var anim = animations[selected]; loadingFields = true;
		editingNew = false;
		animName.text = anim.anim; animPrefix.text = anim.name;
		animFrames.text = Format.list(anim.indices).join(','); animFPS.text = Std.string(anim.fps);
		animAsset.text = Format.field(anim, 'assetPath', '');
		animType.selectedLabel = Format.field(anim, 'animType', 'symbol');
		offsetX.text = Std.string(anim.offsets[0]); offsetY.text = Std.string(anim.offsets[1]); loop.checked = anim.loop;
		animationList.selectedIndex = selected;
		loadingFields = false; replay();
	}
	function replay():Void
	{
		if(preview.hasAnimation(animName.text)) preview.playAnim(animName.text, true);
		previewCamera.focusOn(preview.getMidpoint());
	}
	function applySprite():Void {commitSprite();}
	function commitSprite():Bool
	{
		var next = haxe.Json.parse(haxe.Json.stringify(document));
		return readSpriteSettings(next) && rebuild(next);
	}
	function readSpriteSettings(next:Dynamic):Bool
	{
		var scale = Std.parseFloat(scaleInput.text);
		if(!Math.isFinite(scale) || scale <= 0 || scale > 20) {status.text = 'Scale must be greater than 0 and no more than 20.'; return false;}
		next.image = imageInput.text.trim(); next.scale = scale; next.healthicon = iconInput.text.trim();
		next.flip_x = flip.checked; next.no_antialiasing = pixel.checked;
		if(next.image != document.image) {next.atlas_paths = null; next.vslice = false;}
		return true;
	}
	function applyAnimation():Void {commitAnimation();}
	function commitAnimation(includeSprite:Bool = false):Bool
	{
		var name = animName.text.trim(); var prefix = animPrefix.text.trim();
		var fps = Std.parseInt(animFPS.text);
		if(name == '' || prefix == '' || fps == null || fps < 1 || fps > 240) {status.text = 'Enter a name, frame prefix and FPS between 1 and 240.'; return false;}
		var indices:Array<Int> = [];
		if(animFrames.text.trim() != '') for(value in animFrames.text.split(','))
		{
			var index = Std.parseInt(value.trim());
			if(!~/^[0-9]+$/.match(value.trim()) || index == null || index < 0) {status.text = 'Frame indices must be comma-separated nonnegative integers.'; return false;}
			indices.push(index);
		}
		var x = Std.parseFloat(offsetX.text); var y = Std.parseFloat(offsetY.text);
		if(!Math.isFinite(x) || !Math.isFinite(y)) {status.text = 'Offsets must be numbers.'; return false;}
		var next = haxe.Json.parse(haxe.Json.stringify(document));
		if(includeSprite && !readSpriteSettings(next)) return false;
		var animations = Format.list(next.animations);
		var index = editingNew ? -1 : selected;
		for(i => anim in animations) if(anim.anim == name && i != index) {status.text = 'An animation with that name already exists.'; return false;}
		var animation:Dynamic = {anim: name, name: prefix, fps: fps, loop: loop.checked, indices: indices, offsets: [x, y],
			animType: animType.selectedLabel, assetPath: animAsset.text.trim() == '' ? null : animAsset.text.trim()};
		if(index < 0) {index = animations.length; animations.push(animation);} else animations[index] = animation;
		next.animations = animations;
		if(animation.assetPath != null)
		{
			var paths:Array<String> = next.atlas_paths != null ? cast next.atlas_paths : [next.image];
			if(!paths.contains(animation.assetPath)) paths.push(animation.assetPath);
			next.atlas_paths = paths;
		}
		var previousSelection = selected;
		selected = index;
		if(rebuild(next, name)) return true;
		selected = previousSelection;
		return false;
	}
	function rebuild(next:Dynamic, ?requiredAnimation:String):Bool
	{
		try
		{
			PlayerRoster.inMod(entry.mod, function() {preview.loadCharacterFile(next); return true;});
			if(requiredAnimation != null)
			{
				preview.playAnim(requiredAnimation, true);
				if(preview.isAnimateAtlas ? preview.atlas.anim.getByName(requiredAnimation) == null : !preview.animation.exists(requiredAnimation))
					throw 'No frames matched the animation prefix or label.';
			}
			preview.debugMode = true; document = next; dirty = true;
			refreshList(); showAnimation(); preview.refreshAtlasBounds(); replay(); status.text = 'Preview updated. Save player to add it to character selection.'; return true;
		}
		catch(e:Dynamic)
		{
			PlayerRoster.inMod(entry.mod, function() {preview.loadCharacterFile(document); return true;});
			status.text = 'Could not apply: ' + Std.string(e); return false;
		}
	}
	function newAnimation():Void
	{
		editingNew = true;
		animName.text = ''; animPrefix.text = ''; animFrames.text = ''; animFPS.text = '24';
		offsetX.text = offsetY.text = '0'; animAsset.text = ''; loop.checked = false;
		status.text = 'Enter the new animation, then choose Apply animation.';
	}
	function removeAnimation():Void
	{
		if(document.animations.length <= 1) {status.text = 'Keep at least one animation.'; return;}
		var next = haxe.Json.parse(haxe.Json.stringify(document));
		(cast next.animations:Array<Dynamic>).splice(selected, 1); selected = 0; rebuild(next);
	}
	#if MODS_ALLOWED
	function importSprite():Void
	{
		fileDialog = new lime.ui.FileDialog();
		fileDialog.onSelect.add(function(path:String)
		{
			try
			{
				var base = haxe.io.Path.withoutExtension(path);
				if(!FileSystem.exists(base + '.xml') && !FileSystem.exists(base + '.txt') && !FileSystem.exists(base + '.json'))
					throw 'Place the matching XML, JSON or TXT atlas beside the PNG first.';
				var key = 'player-imports/sprite-' + Std.string(Date.now().getTime());
				FileSystem.createDirectory(Paths.mods('images/player-imports'));
				for(ext in ['png', 'xml', 'json', 'txt'])
					if(FileSystem.exists(base + '.' + ext)) File.copy(base + '.' + ext, Paths.mods('images/' + key + '.' + ext));
				imageInput.text = key; dirty = true;
				status.text = 'Sprite imported. Apply sprite settings, then configure its animation prefixes.';
			}
			catch(e:Dynamic) {status.text = Std.string(e);}
		});
		fileDialog.browse(OPEN, 'png', null, 'Import a player spritesheet');
	}
	#end
	function save():Void
	{
		if(!commitAnimation(true)) return;
		try
		{
			var path = PlayerRoster.save(idInput.text.trim(), nameInput.text, document, entry.mod);
			dirty = false; status.text = 'Saved: ' + path;
			ClientPrefs.data.selectedPlayer = 'player-characters/' + idInput.text.trim();
			ClientPrefs.saveSettings();
		}
		catch(e:Dynamic) {status.text = 'Save failed: ' + Std.string(e);}
	}
	function leave():Void
	{
		if(dirty) openSubState(new Prompt('Discard unsaved player changes?', () -> MusicBeatState.switchState(new states.CharacterSelectState()), null, 'Discard', 'Keep editing'));
		else MusicBeatState.switchState(new states.CharacterSelectState());
	}
	override function update(elapsed:Float)
	{
		if(PsychUIInputText.focusOn == null && subState == null)
		{
			if(FlxG.keys.justPressed.ESCAPE) {leave(); return;}
			if(FlxG.keys.justPressed.W || FlxG.keys.justPressed.S)
			{
				selected = FlxMath.wrap(selected + (FlxG.keys.justPressed.W ? -1 : 1), 0, Std.int(document.animations.length) - 1); showAnimation();
			}
			if(FlxG.keys.justPressed.SPACE) replay();
			if(FlxG.keys.pressed.Q) previewCamera.zoom = Math.max(0.1, previewCamera.zoom - elapsed);
			if(FlxG.keys.pressed.E) previewCamera.zoom = Math.min(3, previewCamera.zoom + elapsed);
			var step = FlxG.keys.pressed.SHIFT ? 10 : 1;
			var dx = FlxG.keys.justPressed.RIGHT ? step : FlxG.keys.justPressed.LEFT ? -step : 0;
			var dy = FlxG.keys.justPressed.DOWN ? step : FlxG.keys.justPressed.UP ? -step : 0;
			if(dx != 0 || dy != 0)
			{
				offsetX.text = Std.string(Format.number(offsetX.text) + dx);
				offsetY.text = Std.string(Format.number(offsetY.text) + dy);
				if(!editingNew)
				{
					var offsets = [Format.number(offsetX.text), Format.number(offsetY.text)];
					document.animations[selected].offsets = offsets;
					preview.addOffset(document.animations[selected].anim, offsets[0], offsets[1]);
					preview.offset.set(offsets[0], offsets[1]); dirty = true;
				}
			}
			if(FlxG.keys.justPressed.A || FlxG.keys.justPressed.D)
			{
				var advance = FlxG.keys.justPressed.A ? -1 : 1;
				if(preview.isAnimateAtlas) {preview.atlas.anim.pause(); preview.atlas.anim.curFrame += advance;}
				else if(preview.animation.curAnim != null) {preview.animation.pause(); preview.animation.curAnim.curFrame += advance;}
			}
		}
		super.update(elapsed);
	}
	override function destroy()
	{
		PsychUIInputText.focusOn = null;
		super.destroy();
	}
}
