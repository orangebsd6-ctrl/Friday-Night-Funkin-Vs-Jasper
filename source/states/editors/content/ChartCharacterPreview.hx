package states.editors.content;

import objects.Character;
import objects.StrumNote;

class ChartCharacterPreview extends FlxSpriteGroup
{
	var characters:Array<Character> = [];
	var receptors:Array<StrumNote> = [];
	var heldUntil:Array<Float> = [];
	var girlfriendIndex:Int = -1;
	var extraIndex:Int = -1;
	var girlfriendName:String;
	var names:Array<FlxText> = [];
	var panelWidth:Float;
	var songTime:Float = 0;
	var lastBeat:Int = -1;
	var mod:String;
	var extraName:String;
	var extraPlayer:Bool = false;

	public function new(x:Float, y:Float, width:Float)
	{
		super(x, y);
		panelWidth = width;
		scrollFactor.set();
		add(new FlxSprite().makeGraphic(Std.int(width), 480, 0xEF151B2A));
		var title = new FlxText(14, 12, width - 28, 'LIVE PREVIEW', 20);
		title.setFormat(Paths.font('vcr.ttf'), 20, 0xFF65E4D1, CENTER); add(title);
		add(new FlxSprite(18, 420).makeGraphic(Std.int(width - 36), 2, 0xFF566783));
		for(side in 0...2)
		{
			var name = new FlxText(side * width / 2 + 8, 442, width / 2 - 16, side == 0 ? 'OPPONENT' : 'PLAYER', 14);
			name.alignment = CENTER; names.push(name); add(name);
			for(direction in 0...backend.MultiKey.count(PlayState.SONG))
			{
				var receptor = new StrumNote(0, 0, direction, side);
				receptor.playAnim('static');
				receptor.setGraphicSize(Math.min(36,(width/2-20)/backend.MultiKey.count(PlayState.SONG))); receptor.updateHitbox();
				receptor.setPosition(side * width / 2 + 10 + direction * (width/2-20)/backend.MultiKey.count(PlayState.SONG), 54);
				receptors.push(receptor); add(receptor);
			}
		}
		var girlfriendLabel = new FlxText(8, 442, width / 3 - 16, '', 11);
		girlfriendLabel.alignment = CENTER; girlfriendLabel.visible = false; names.push(girlfriendLabel); add(girlfriendLabel);
	}

	public function reload(opponent:String, player:String, ?extra:String, ?extraOnPlayer:Bool = false, ?girlfriend:String):Void
	{
		if(characters.length >= 2 && characters[0].curCharacter == opponent && characters[1].curCharacter == player && mod == Mods.currentModDirectory && extraName == extra && extraPlayer == extraOnPlayer && girlfriendName == girlfriend) return;
		for(character in characters) {remove(character); character.destroy();}
		characters = []; mod = Mods.currentModDirectory; extraName = extra; extraPlayer = extraOnPlayer; girlfriendName = girlfriend;
		girlfriendIndex = extraIndex = -1;
		var ids = [opponent, player];
		if(girlfriend != null && girlfriend.length > 0 && girlfriend != 'invisible') {girlfriendIndex = 2; ids.push(girlfriend);}
		var columns = ids.length;
		names[2].visible = columns == 3;
		for(side => id in ids)
		{
			var column = columns == 3 ? (side == 0 ? 0 : side == 1 ? 2 : 1) : side;
			var character = new ChartPreviewCharacter(id, side == 1);
			character.debugMode = true;
			character.scrollFactor.set();
			var fit = Math.min((panelWidth / columns - 28) / Math.max(1, character.width), 292 / Math.max(1, character.height));
			character.scale.scale(fit); character.updateHitbox();
			character.setPosition(column * panelWidth / columns + (panelWidth / columns - character.width) / 2, 416 - character.height);
			character.cameras = cameras;
			add(character); characters.push(character);
			names[side].x = x + column * panelWidth / columns + 8;
			names[side].fieldWidth = panelWidth / columns - 16;
			names[side].size = Std.int(Math.min(columns == 3 ? 11 : 14, Math.max(8,(panelWidth / columns - 16)/10)));
			names[side].text = (side == 0 ? 'OPPONENT' : side == 1 ? 'PLAYER' : 'GIRLFRIEND') + '\n' + id;
		}
		if(extra != null && extra.trim().length > 0)
		{
			var character = new ChartPreviewCharacter(extra, extraOnPlayer);
			character.debugMode = true; character.scrollFactor.set();
			var fit = Math.min((panelWidth / 4 - 18) / Math.max(1, character.width), 220 / Math.max(1, character.height));
			character.scale.scale(fit); character.updateHitbox();
			character.setPosition((extraOnPlayer ? panelWidth / 2 : 0) + 5, 416 - character.height);
			character.cameras = cameras;
			extraIndex = characters.length;
			add(character); characters.push(character);
		}
		resetPreview();
	}
	function dance(character:Character):Void
	{
		character.debugMode = false; character.specialAnim = false; character.dance(); character.debugMode = true;
	}
	public function resetPreview():Void
	{
		heldUntil = [for(_ in characters) 0.0]; lastBeat = -1;
		for(character in characters) dance(character);
		for(receptor in receptors) {receptor.playAnim('static'); receptor.resetAnim = 0;}
	}
	public function timeline(time:Float, beat:Int, playing:Bool, rate:Float):Void
	{
		if(time < songTime || Math.abs(time - songTime) > 500) resetPreview();
		songTime = time;
		for(side => character in characters)
		{
			character.active = playing;
			if(character.isAnimateAtlas) character.atlas.anim.timeScale = rate;
			else character.animation.timeScale = rate;
			if(playing && heldUntil[side] <= time && (heldUntil[side] > 0 || beat != lastBeat))
			{
				heldUntil[side] = 0; dance(character);
			}
			else if(playing && character.isAnimationFinished() && character.hasAnimation(character.getAnimationName() + '-hold'))
				character.playAnim(character.getAnimationName() + '-hold');
		}
		for(receptor in receptors) receptor.active = playing;
		lastBeat = beat;
	}
	public function hit(note:objects.Note, alt:Bool):Void
	{
		var direction = note.noteData;
		if(direction < 0 || direction >= backend.MultiKey.count(PlayState.SONG) || characters.length < 2) return;
		var side = note.mustPress ? 1 : 0;
		if(note.noteType == 'qt-go-go-go-note')
		{
			for(route in backend.vslice.NoteKinds.routes(note.noteType, note.vsliceParams, note.singData))
			{
				var index = route.role == 2 ? girlfriendIndex : route.role;
				if(index < 0) continue;
				if(backend.vslice.NoteKinds.play(characters[index], route.animation)) hold(index, note.sustainLength);
			}
		}
		else if(!note.noAnimation)
		{
			var index = note.gfNote ? girlfriendIndex : side;
			if(index >= 0) sing(index, note, alt);
			if(!note.mustPress && extraIndex >= 0) sing(extraIndex, note, alt);
		}
		var receptor = receptors[side * backend.MultiKey.count(PlayState.SONG) + direction];
		receptor.playAnim('confirm', true);
		receptor.resetAnim = Math.max(0.12, note.sustainLength / 1000);
	}
	function sing(index:Int, note:objects.Note, alt:Bool):Void
	{
		var character = characters[index];
		var name = 'sing' + ['LEFT', 'DOWN', 'UP', 'RIGHT'][note.singData];
		if(alt && character.hasAnimation(name + '-alt')) name += '-alt';
		if(note.noteType == 'Hey!' && character.hasAnimation('hey')) name = 'hey';
		if(backend.vslice.NoteKinds.play(character, name)) hold(index, note.sustainLength);
	}
	function hold(index:Int, duration:Float):Void
		heldUntil[index] = songTime + Math.max(duration, Conductor.stepCrochet * characters[index].singDuration);
}

/** Preview scaling must also scale classic animation offsets and pivot placement. */
private class ChartPreviewCharacter extends Character
{
	public function new(id:String, player:Bool) {super(0,0,id,player,true);refreshAtlasBounds();}
	override public function draw():Void
	{
		var ox=origin.x,oy=origin.y,dx=offset.x,dy=offset.y;
		origin.set(0,0);
		if(!isVSlice)offset.set(dx*scale.x,dy*scale.y);
		super.draw();
		origin.set(ox,oy);offset.set(dx,dy);
	}
}
