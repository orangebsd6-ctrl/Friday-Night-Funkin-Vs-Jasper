package objects.freeplay;

import flixel.graphics.frames.FlxAtlasFrames;
import states.FreeplayState;

/** H-Slice+JS Freeplay presentation, adapted to Jasper's lazy song catalog.
 * Upstream credits and license: assets/shared/data/freeplay/hslice/NOTICE.txt.
 */
@:access(states.FreeplayState)
class HSliceFreeplayView extends FlxSpriteGroup
{
	public static final filters = ['#', 'fav', 'ALL', 'A-B', 'C-D', 'E-H', 'I-L', 'M-N', 'O-R', 'S', 'T', 'U-Z'];
	public var filterIndex:Int = 2;
	public var ready(get, never):Bool;
	public var confirmDelay(get, never):Float;
	var state:FreeplayState;
	var pico:Bool;
	var fill:FlxSprite;
	var dad:FlxSprite;
	var top:FlxSprite;
	var difficulty:FlxSprite;
	var fallbackDifficulty:FlxText;
	var arrows:Array<FlxSprite> = [];
	var digits:Array<FlxSprite> = [];
	var completion:FlxText;
	var collection:FlxText;
	var heading:FlxText;
	var hint:FlxText;
	var albumTitle:FlxSprite;
	var albumKey:String;
	var dataRevision:String;
	var cells:Array<FreeplayCapsule> = [];
	var scrollTexts:Array<FlxText> = [];
	var scrollSpeeds:Array<Float> = [];
	var picoLayers:Array<flixel.addons.display.FlxBackdrop> = [];
	var glow:FlxSprite;
	var highscore:FlxSprite;
	var nextHighscore:Float = 15;
	var lastBeat:Int = -1;
	var clock:Float = 0;
	var introDuration:Float = 0.85;
	var idleTime:Float = 0;
	var confirming:Bool = false;
	var djData:Dynamic;
	#if flxanimate
	var dj:FreeplayAtlas;
	var album:FreeplayAtlas;
	var letters:Array<FreeplayAtlas> = [];
	var stars:FreeplayAtlas;
	var confirmCard:FreeplayAtlas;
	var starRating:Int = 0;
	#end
	static final numberNames = ['ZERO', 'ONE', 'TWO', 'THREE', 'FOUR', 'FIVE', 'SIX', 'SEVEN', 'EIGHT', 'NINE'];

	public static function atlas(key:String):FlxAtlasFrames
	{
		var path = Paths.getPath('images/freeplay/hslice/' + key + '.xml', TEXT);
		#if sys
		return FlxAtlasFrames.fromSparrow(Paths.image('freeplay/hslice/' + key), File.getContent(path));
		#else
		return FlxAtlasFrames.fromSparrow(Paths.image('freeplay/hslice/' + key), openfl.Assets.getText(path));
		#end
	}

	public function new(state:FreeplayState)
	{
		super(); this.state = state;
		filterIndex = filters.indexOf(state.listFilter);
		var selectedPlayer = ClientPrefs.data.characterSelect ? backend.PlayerRoster.selectedPlayable() : null;
		pico = ClientPrefs.data.characterSelect && selectedPlayer != null && selectedPlayer.character.startsWith('pico');
		var dataPath = Paths.getPath('data/freeplay/hslice/' + (pico ? 'pico' : 'bf') + '-dj.json', TEXT);
		djData = haxe.Json.parse(#if sys File.getContent(dataPath) #else openfl.Assets.getText(dataPath) #end);
		fill = new FlxSprite().makeGraphic(1, 1, pico ? 0xFF66D3EC : 0xFFFFD863); add(fill);
		var rows = [220, 335, 160, 397, 285, 450];
		for(i in 0...(pico ? 0 : rows.length))
		{
			var text = i < 2 || i == 5 ? djData.text1 : i == 4 ? djData.text3 : djData.text2;
			var line = new FlxText(0, rows[i], 0, text + '   ' + text + '   ' + text + '   ', i < 2 || i == 5 ? 60 : 43);
			line.setFormat(Paths.font(i < 2 || i == 5 ? 'freeplay-pixel.ttf' : '5by7_b.ttf'), i < 2 || i == 5 ? 60 : 43,
				pico ? 0xFFB8F6FC : i == 4 ? FlxColor.WHITE : i < 2 ? 0xFFFF9963 : 0xFFFFF383);
			line.antialiasing = false; scrollTexts.push(line); scrollSpeeds.push(i < 2 || i == 5 ? -3.8 : i == 4 ? 3.5 : 6.8); add(line);
		}
		if(pico)
		{
			for(i in 0...4)
			{
				var layer = new flixel.addons.display.FlxBackdrop(null, X, i == 3 ? 15 : 20);
				if(i == 2)
				{
					layer.frames = atlas('backingCards/pico/topLoop');
					layer.animation.addByPrefix('base', 'base', 24, false); layer.animation.play('base');
				}
				else layer.loadGraphic(Paths.image('freeplay/hslice/backingCards/pico/' + (i == 3 ? 'middleLoop' : 'lowerLoop')));
				layer.y = [200, 406, 80, 346][i];
				layer.velocity.x = [110, -110, -220, 220][i];
				if(i == 0) {layer.flipX = true; layer.alpha = 0.39;}
				picoLayers.push(layer); add(layer);
			}
			var bar = new FlxSprite(-10, 239).loadGraphic(Paths.image('freeplay/hslice/backingCards/pico/blueBar'));
			bar.blend = MULTIPLY; bar.alpha = 0.4; add(bar);
		}
		glow = new FlxSprite(-300, 330).loadGraphic(Paths.image('freeplay/hslice/' + (pico ? 'backingCards/pico/glow' : 'beatglow')));
		glow.blend = ADD; glow.alpha = 0; add(glow);
		dad = new FlxSprite(524 * 0.74).loadGraphic(Paths.image('freeplay/hslice/' + (pico ? 'freeplayBGdadPico' : 'freeplayBGdad')));
		dad.setGraphicSize(0, 720); dad.updateHitbox();
		// Keep the angled edge even when optional gameplay shaders are disabled.
		dad.shader = new FreeplayAngleMask(); add(dad);
		#if flxanimate
		if(ClientPrefs.data.freeplayCharacterArt)
		{
			dj = new FreeplayAtlas(640, 366, pico ? 'freeplay-pico' : 'freeplay-boyfriend');
			for(animation in (cast djData.animations:Array<Dynamic>)) dj.anim.addBySymbol(animation.name, animation.prefix + '\\', 24, animation.name == 'idle');
			add(dj); playDJ('intro');
			introDuration = Math.max(0.85, dj.anim.length / 24);
			confirmCard = new FreeplayAtlas(pico ? 5 : 640, pico ? 55 : 370, pico ? 'backingCards/pico/pico-confirm' : 'backing-text-yeah');
			confirmCard.visible = false;
			insert(members.indexOf(dad), confirmCard);
		}
		album = new FreeplayAtlas(640, 360, 'albumRoll/freeplayAlbum'); add(album);
		album.anim.onComplete.add(function() {if(!confirming) album.label('idle', true);});
		albumTitle = new FlxSprite(925, 500); add(albumTitle);
		stars = new FreeplayAtlas(140, 39, 'freeplayStars'); stars.anim.play('diff stars'); stars.anim.pause(); add(stars);
		#else
		albumTitle = new FlxSprite(925, 500); add(albumTitle);
		#end
		for(i in 0...9) {var cell = new FreeplayCapsule(pico); cells.push(cell); add(cell);}
		difficulty = new FlxSprite(); add(difficulty);
		fallbackDifficulty = new FlxText(70, 90, 250, '', 60);
		fallbackDifficulty.setFormat(Paths.font('hslice-vcr.ttf'), 60, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK); add(fallbackDifficulty);
		for(i in 0...2)
		{
			var arrow = new FlxSprite(i == 0 ? 20 : 325, 70);
			arrow.frames = atlas('freeplaySelector/freeplaySelector' + (pico ? '_pico' : ''));
			arrow.animation.addByPrefix('idle', 'arrow pointer loop', 24, true); arrow.animation.play('idle');
			arrow.flipX = i == 1; arrows.push(arrow); add(arrow);
		}
		#if flxanimate
		for(i in 0...5)
		{
			var letter = new FreeplayAtlas(450 + i * 80, 125, 'sortedLetters');
			letter.scale.set(i == 2 ? 1 : 0.8, i == 2 ? 1 : 0.8); letters.push(letter); add(letter);
			if(i < 4) add(new FlxSprite(460 + i * 80, 95).loadGraphic(Paths.image('freeplay/hslice/seperator')));
		}
		#end
		for(i in 0...2)
		{
			var arrow = new FlxSprite(i == 0 ? 380 : 780, 90).loadGraphic(Paths.image('freeplay/hslice/miniArrow'));
			arrow.flipX = i == 0; add(arrow);
		}
		highscore = new FlxSprite(860, 70); highscore.frames = atlas('highscore');
		highscore.animation.addByPrefix('idle', 'highscore small instance 1', 24, false); highscore.animation.play('idle'); add(highscore);
		add(new FlxSprite(1165, 65).loadGraphic(Paths.image('freeplay/hslice/clearBox')));
		completion = new FlxText(1180, 87, 55, '0', 30);
		completion.setFormat(Paths.font('hslice-vcr.ttf'), 30, FlxColor.WHITE, RIGHT); add(completion);
		for(i in 0...7)
		{
			var digit = new FlxSprite(927 + i * 45, 120); digit.frames = atlas(pico ? 'digital_numbers_pico' : 'digital_numbers');
			for(n in 0...10) digit.animation.addByPrefix(Std.string(n), numberNames[n] + ' DIGITAL', 24, false);
			digit.scale.set(0.4, 0.4); digit.animation.play('0'); digit.updateHitbox(); digits.push(digit); add(digit);
		}
		top = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK); add(top);
		heading = new FlxText(8, 8, 0, 'FREEPLAY', 48); heading.font = Paths.font('hslice-vcr.ttf'); add(heading);
		collection = new FlxText(8, 8, 1264, 'OFFICIAL OST', 48); collection.setFormat(Paths.font('hslice-vcr.ttf'), 48, FlxColor.WHITE, RIGHT); add(collection);
		hint = new FlxText(235, 18, 660, ClientPrefs.data.characterSelect ? 'Press [TAB] to change characters' : 'Character Select is off', 32);
		hint.setFormat(Paths.font('freeplay-pixel.ttf'), 32, 0xFF5F5F5F, CENTER); add(hint);
		changeFilter(0); layout();
	}

	function get_confirmDelay():Float return pico ? 1.45 : 1.0;

	function get_ready():Bool return clock >= introDuration && !confirming;

	function playDJ(name:String):Void
	{
		#if flxanimate
		if(dj == null) return;
		dj.anim.play(name, true);
		dj.anim.curInstance.matrix.copyFrom(dj.anim.stageInstance.matrix);
		for(animation in (cast djData.animations:Array<Dynamic>)) if(animation.name == name) dj.offset.set(animation.offsets[0], animation.offsets[1]);
		#end
	}

	public function layout():Void
	{
		setPosition((FlxG.width - 1280) / 2, (FlxG.height - 720) / 2);
		fill.setPosition(0, 0); fill.setGraphicSize(FlxG.width, FlxG.height); fill.updateHitbox();
		top.setPosition(0, 0); top.setGraphicSize(FlxG.width, Std.int(y + 64)); top.updateHitbox();
		FlxG.camera.scroll.set();
	}

	public function changeFilter(change:Int):Void
	{
		filterIndex = FlxMath.wrap(filterIndex + change, 0, filters.length - 1);
		#if flxanimate
		for(i => letter in letters)
		{
			var index = FlxMath.wrap(filterIndex + i - 2, 0, filters.length - 1);
			letter.anim.play(filters[index].replace('-', '') + ' move', true);
			if(i != 2) letter.anim.pause();
		}
		#end
	}

	public function refresh():Void
	{
		idleTime = 0;
		var image = 'freeplay/hslice/freeplayDifficulties/freeplay' + Paths.formatToSongPath(state.listDifficulty);
		difficulty.visible = Paths.fileExists('images/' + image + '.png', IMAGE);
		fallbackDifficulty.visible = !difficulty.visible;
		if(difficulty.visible) {difficulty.loadGraphic(Paths.image(image)); difficulty.setPosition(x + 196 - difficulty.width / 2, y + 80);}
		fallbackDifficulty.text = state.listDifficulty.toUpperCase();
		var song = state.songs[state.curSelected];
		heading.visible = hint.visible = collection.visible = !ClientPrefs.data.modCategorising;
		collection.text = song.randomSelection || song.folder == '' || song.folder == 'base-game-erect' ? 'OFFICIAL OST' : song.folder.toUpperCase();
		collection.size = 48;
		if(collection.textField.textWidth > 470) collection.size = Std.int(Math.max(16, 48 * 470 / collection.textField.textWidth));
		var data = state.getFreeplayMetadata(song);
		var key:String = data != null && data.album != null ? data.album : null;
		#if flxanimate
		if(key != albumKey)
		{
			albumKey = key;
			var cover = key != null && ~/^[a-zA-Z0-9_-]+$/.match(key) ? 'freeplay/vslice/albums/' + key : '';
			album.visible = cover != '' && Paths.fileExists('images/' + cover + '.png', IMAGE);
			albumTitle.visible = album.visible && Paths.fileExists('images/' + cover + '-text.xml', TEXT);
			if(album.visible) {album.albumGraphic(Paths.image(cover)); album.label(clock < 1 ? 'intro' : 'switch');}
			if(albumTitle.visible)
			{
				albumTitle.frames = Paths.getSparrowAtlas(cover + '-text');
				albumTitle.animation.addByPrefix('idle', 'idle0', 24, true); albumTitle.animation.play('idle', true);
			}
		}
		if(key == null) album.visible = albumTitle.visible = false;
		starRating = state.songDifficultyRating(song);
		stars.visible = !song.randomSelection && starRating > 0;
		if(stars.visible) {stars.anim.play('diff stars', true, false, Std.int(Math.min(14, starRating - 1) * 100)); stars.anim.resume();}
		#end
		var revision = state.listDifficulty + '/' + (ClientPrefs.data.freeplayFavorites == null ? '' : ClientPrefs.data.freeplayFavorites.join(','));
		if(revision != dataRevision) {for(cell in cells) cell.invalidate(); dataRevision = revision;}
	}

	public function displayScore(score:Int, accuracy:Float):Void
	{
		var value = StringTools.lpad(Std.string(Std.int(Math.max(0, score))), '0', 7);
		if(value.length > 7) value = '9999999';
		for(i => digit in digits)
		{
			var n = value.charAt(i);
			if(digit.animation.name != n) {digit.animation.play(n, true); digit.updateHitbox(); if(n == '1') digit.offset.x -= 15;}
		}
		completion.text = Std.string(Std.int(accuracy * 100));
	}

	public function renderRows(position:Float):Void
	{
		var minimum = Std.int(Math.max(0, Math.floor(position) - 3));
		var maximum = Std.int(Math.min(state.visibleSongs.length, minimum + cells.length));
		for(cell in cells) cell.exists = cell.active = false;
		for(row in minimum...maximum)
		{
			var index = state.visibleSongs[row];
			var cell = cells[row % cells.length];
			if(cell.songIndex != index)
			{
				var song = state.songs[index];
				var oldMod = Mods.currentModDirectory; Mods.currentModDirectory = song.folder;
				var week = backend.WeekData.weeksLoaded.get(backend.WeekData.weeksList[song.week]);
				var name = week == null ? '' : week.fileName.toLowerCase();
				var pattern = ~/^week([0-9]+)$/;
				name = name == 'tutorial' || name == 'week0' ? 'TUTORIAL' : pattern.match(name) ? 'WEEK ' + pattern.matched(1) : '';
				var data = state.getFreeplayMetadata(song);
				cell.bind(index, song, data, name, state.songDifficultyRating(song), state.isFavorite(song),
					song.randomSelection ? 0 : backend.Highscore.getScore(song.songName, state.difficultyIndex(song)),
					song.randomSelection ? 0 : backend.Highscore.getRating(song.songName, state.difficultyIndex(song)));
				Mods.currentModDirectory = oldMod;
			}
			cell.exists = cell.active = true;
			cell.row = row; cell.select(index == state.curSelected);
			var relative = row + 1 - position;
			cell.setPosition(x + 270 + 60 * Math.sin(relative), y + relative * 115.6 + 120 - (relative < 0 ? 150 : relative > 4 ? -10 : 0));
		}
	}

	public function confirm():Void
	{
		confirming = true; playDJ('confirm');
		for(text in scrollTexts) text.visible = false;
		fill.color = 0xFFFEDA00;
		for(layer in picoLayers) layer.visible = false;
		#if flxanimate
		if(confirmCard != null) {confirmCard.visible = true; confirmCard.anim.play('', true);}
		#end
		for(cell in cells) if(!cell.selected) {cell.exists = false; cell.active = false;}
	}

	public function cancelConfirm():Void
	{
		confirming = false; playDJ('idle');
		for(text in scrollTexts) text.visible = true;
		fill.color = pico ? 0xFF66D3EC : 0xFFFFD863;
		for(layer in picoLayers) layer.visible = true;
		#if flxanimate if(confirmCard != null) confirmCard.visible = false; #end
	}

	override function update(elapsed:Float):Void
	{
		clock += elapsed; idleTime += elapsed;
        if(ready && !state.player.playingMusic && state.persistentUpdate && FlxG.mouse.justPressed)
        {
            if(FlxG.mouse.overlaps(arrows[0])) state.changeDiff(-1);
            else if(FlxG.mouse.overlaps(arrows[1])) state.changeDiff(1);
            else
            {
                var point = FlxG.mouse.getWorldPosition();
                if(point.y >= y + 75 && point.y < y + 170 && point.x >= x + 380 && point.x < x + 800)
                {
                    state.changeFilter(point.x < x + 600 ? -1 : 1);
                }
                else for(cell in cells) if(cell.exists && point.x >= cell.x + 60 && point.x <= cell.x + 550 && point.y >= cell.y + 13 && point.y <= cell.y + 119)
                {
                    if(cell.selected) state.requestPlay();
                    else state.changeSelection(cell.row - state.selectionRow());
                    break;
                }
                point.put();
            }
        }

		if(clock >= nextHighscore) {highscore.animation.play('idle', true); nextHighscore = clock + FlxG.random.float(20, 60);}
		if(clock >= introDuration && !confirming)
		{
			var beat = Std.int((FlxG.sound.music == null ? clock * 1000 : FlxG.sound.music.time) / Math.max(250, Conductor.crochet));
			if(beat != lastBeat) {lastBeat = beat; glow.alpha = ClientPrefs.data.flashing ? 0.5 : 0.12;}
		}
		glow.alpha *= Math.exp(-elapsed * 8);
		for(i => line in scrollTexts)
		{
			line.x -= scrollSpeeds[i] * elapsed * 60;
			var span = line.width / 3;
			if(line.x < x - span) line.x += span;
			else if(line.x > x) line.x -= span;
		}
		#if flxanimate
		if(dj != null && dj.anim.finished && !confirming) playDJ('idle');
		if(idleTime >= 60 && !confirming) {playDJ('idleEasterEgg'); idleTime = 0;}
		if(starRating > 0 && stars.anim.curFrame >= Std.int(Math.min(15, starRating) * 100)) stars.anim.curFrame = Std.int((Math.min(15, starRating) - 1) * 100);
		#end
		super.update(elapsed);
	}

	override function destroy():Void {state = null; super.destroy();}
}

/** H-Slice's angled backing-card mask. */
class FreeplayAngleMask extends flixel.system.FlxAssets.FlxShader
{
	@:glFragmentSource('
		#pragma header
		void main() {
			vec2 uv = openfl_TextureCoordv;
			vec4 color = flixel_texture2D(bitmap, uv);
			color *= smoothstep(90.0 * uv.y / openfl_TextureSize.x - 0.001, 90.0 * uv.y / openfl_TextureSize.x + 0.001, uv.x);
			gl_FragColor = color;
		}')
	public function new() {super();}
}
