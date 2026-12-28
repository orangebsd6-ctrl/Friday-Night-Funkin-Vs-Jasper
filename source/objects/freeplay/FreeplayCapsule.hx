package objects.freeplay;

import flixel.math.FlxRect;
import openfl.filters.GlowFilter;

/** Pooled H-Slice song capsule. Coordinates and timing follow SongMenuItem. */
class FreeplayCapsule extends FlxSpriteGroup
{
	public var songIndex(default, null):Int = -1;
	public var row:Int;
	public var selected:Bool = false;
	var capsule:FlxSprite;
	var title:FlxText;
	var week:FlxText;
	var bpm:FlxSprite;
	var difficulty:FlxSprite;
	var big:Array<FlxSprite> = [];
	var small:Array<FlxSprite> = [];
	var heart:FlxSprite;
	var rank:FlxSprite;
	var icon:FlxSprite;
	var age:Float = 0;
	var scrollAge:Float = 0;
	var titleWidth:Float = 290;
	var titleBaseX:Float = 159.12;
	static final digits = ['ZERO', 'ONE', 'TWO', 'THREE', 'FOUR', 'FIVE', 'SIX', 'SEVEN', 'EIGHT', 'NINE'];

	public function new(pico:Bool)
	{
		super();
		capsule = new FlxSprite();
		capsule.frames = HSliceFreeplayView.atlas('freeplayCapsule/capsule/freeplayCapsule' + (pico ? '_pico' : ''));
		capsule.animation.addByPrefix('selected', 'mp3 capsule w backing0', 24, false);
		capsule.animation.addByPrefix('idle', 'mp3 capsule w backing NOT SELECTED', 24, false);
		capsule.animation.play('idle');
		capsule.scale.set(0.8, 0.8);
		add(capsule);
		bpm = new FlxSprite(144, 87).loadGraphic(Paths.image('freeplay/hslice/freeplayCapsule/bpmtext'));
		bpm.scale.set(0.9, 0.9); add(bpm);
		difficulty = new FlxSprite(414, 87).loadGraphic(Paths.image('freeplay/hslice/freeplayCapsule/difficultytext'));
		difficulty.scale.set(0.9, 0.9); add(difficulty);
		for(i in 0...2) {var n = digit(466 + i * 30, 32, true); big.push(n); add(n);}
		for(i in 0...3) {var n = digit(185 + i * 11, 88.5, false); small.push(n); add(n);}
		title = new FlxText(titleBaseX, 39, 0, '', 32);
		title.setFormat(Paths.font('freeplay-pixel.ttf'), 32, FlxColor.WHITE);
		title.antialiasing = false;
		title.textField.filters = [new GlowFilter(pico ? 0xFF8200 : 0x00CCFF, 1, 5, 5, 2)];
		add(title);
		week = new FlxText(298, 87, 110, '', 17);
		week.setFormat(Paths.font('5by7_b.ttf'), 17, 0xFF252432, CENTER); add(week);
		heart = new FlxSprite(405, 40); heart.frames = HSliceFreeplayView.atlas('favHeart');
		heart.animation.addByPrefix('fav', 'favorite heart', 24, false); heart.animation.play('fav');
		heart.setGraphicSize(50, 50); heart.updateHitbox(); add(heart);
		rank = new FlxSprite(420, 41); rank.frames = HSliceFreeplayView.atlas('rankbadges');
		for(name in ['LOSS', 'GOOD', 'GREAT', 'EXCELLENT', 'PERFECT', 'PERFECT rank GOLD'])
			rank.animation.addByPrefix(name, name.indexOf('rank') >= 0 ? name : name + ' rank0', 24, false);
		add(rank);
		exists = active = false;
	}

	function digit(x:Float, y:Float, large:Bool):FlxSprite
	{
		var result = new FlxSprite(x, y);
		result.frames = HSliceFreeplayView.atlas('freeplayCapsule/' + (large ? 'bignumbers' : 'smallnumbers'));
		for(i in 0...10) result.animation.addByPrefix(digits[i], digits[i], 24, false);
		result.animation.play('ZERO'); result.scale.set(0.9, 0.9);
		return result;
	}

	public function bind(index:Int, song:states.FreeplayState.SongMetadata, data:Dynamic, weekName:String, rating:Int, favorite:Bool, score:Int, accuracy:Float):Void
	{
		songIndex = index;
		age = scrollAge = 0;
		title.text = song.displayName;
		week.text = weekName;
		var tempo = data != null && data.bpm != null ? Std.int(data.bpm) : 0;
		for(i in 0...3) small[i].animation.play(digits[Std.int(tempo / Math.pow(10, 2 - i)) % 10]);
		for(i in 0...2) big[i].animation.play(digits[Std.int(Math.min(99, Math.max(0, rating)) / Math.pow(10, 1 - i)) % 10]);
		heart.visible = favorite && !song.randomSelection;
		rank.visible = !song.randomSelection && score > 0;
		if(rank.visible) rank.animation.play(accuracy >= 1 ? 'PERFECT rank GOLD' : accuracy >= 0.95 ? 'PERFECT' : accuracy >= 0.90 ? 'EXCELLENT' : accuracy >= 0.8 ? 'GREAT' : accuracy >= 0.6 ? 'GOOD' : 'LOSS', true);
		titleWidth = 290 - (heart.visible ? 45 : 0) - (rank.visible ? 45 : 0);
		heart.x = x + (rank.visible ? 370 : 405);
		bpm.visible = difficulty.visible = week.visible = !song.randomSelection;
		for(n in big) n.visible = !song.randomSelection;
		for(n in small) n.visible = !song.randomSelection;
		if(icon != null) {remove(icon, true); var graphic = icon.graphic; icon.destroy(); Paths.releasePreviewGraphic(graphic); icon = null;}
		if(!song.randomSelection)
		{
			var key = 'freeplay/vslice/characters/' + song.songCharacter;
			if(~/^[a-zA-Z0-9_-]+$/.match(song.songCharacter) && Paths.fileExists('images/' + key + '.xml', TEXT))
			{
				icon = new FlxSprite(60, 14);
				icon.frames = Paths.getSparrowAtlas(key);
				icon.animation.addByPrefix('idle', 'idle', 10, true); icon.animation.play('idle');
				icon.scale.set(2, 2); icon.antialiasing = false;
			}
			else
			{
				icon = new objects.HealthIcon(song.songCharacter);
				icon.scale.set(0.58, 0.58); icon.setPosition(60, 14);
			}
			add(icon);
		}
	}

	public function invalidate():Void {songIndex = -1;}

	public function select(value:Bool):Void
	{
		if(value != selected) scrollAge = 0;
		selected = value;
		var animation = selected ? 'selected' : 'idle';
		if(capsule.animation.name != animation) capsule.animation.play(animation, true);
		title.alpha = selected ? 1 : 0.6;
		capsule.color = selected ? FlxColor.WHITE : 0xFFB9B9C2;
	}

	override function update(elapsed:Float):Void
	{
		age += elapsed; scrollAge += elapsed;
		var squash = [1.7, 1.8, 0.85, 0.85, 0.97, 0.97, 1.0];
		var frame = Std.int(age * 24);
		var value = frame < squash.length ? squash[frame] : 1;
		capsule.scale.set(value * 0.8, 0.8 / value);
		var distance = Math.max(0, title.width - titleWidth);
		var progress = selected && scrollAge > 0.6 ? ((scrollAge - 0.6) % 5.2) : 0;
		var amount = progress < 2 ? progress / 2 : progress < 2.6 ? 1 : progress < 4.6 ? 1 - (progress - 2.6) / 2 : 0;
		var scroll = distance * amount;
		title.x = x + titleBaseX - scroll;
		title.clipRect = new FlxRect(scroll, 0, titleWidth, title.height);
		super.update(elapsed);
	}
}
