package states;

import backend.WeekData;
import backend.Highscore;
import backend.Song;

import objects.HealthIcon;
import objects.MusicPlayer;
import objects.Character;

import options.GameplayChangersSubstate;
import substates.ResetScoreSubState;
// import options.PlayerChangerSubState_rfeeiu;
// import substates.PlayerSubState;

import flixel.math.FlxMath;
import flixel.util.FlxDestroyUtil;

import openfl.utils.Assets;

import haxe.Json;

#if MODS_ALLOWED
import sys.FileSystem;
#end

private typedef FreeplayCursor =
{
	var difficulty:String;
	var filter:String;
	var song:String;
	var category:String;
	var categoryDifficulties:Map<String, String>;
	var selections:Map<String, String>;
}

class FreeplayState extends MusicBeatState
{
	static final cursors:Map<String, FreeplayCursor> = [];
	var songs:Array<SongMetadata> = [];
	var difficultyNames:Array<String> = [];
	var allDifficultyNames:Array<String> = [];
	var difficultyLists:Map<String, Array<Int>> = [];
	var modCategories:Array<String> = [];
	var categoryFolder:String = '';
	var categoryNames:Map<String, String> = [];
	var categoryText:FlxText;
	var previousModText:FlxText;
	var nextModText:FlxText;
	var visibleSongs:Array<Int> = [];
	var cursor:FreeplayCursor;
	var listDifficulty:String;
	var listFilter:String = 'ALL';
	var playerFilter:backend.FreeplayPlayerFilter;

	function selectionRow():Int return Std.int(Math.max(0, visibleSongs.indexOf(curSelected)));

	function songKey(song:SongMetadata):String
		return song.randomSelection ? 'Random' : Json.stringify([song.folder, WeekData.weeksList[song.week], Paths.formatToSongPath(song.songName)]);

	function listKey():String
		return Json.stringify([ClientPrefs.data.modCategorising ? categoryFolder : null, Paths.formatToSongPath(listDifficulty), listFilter]);

	function categoryName():String
	{
		if(categoryNames.exists(categoryFolder)) return categoryNames.get(categoryFolder);
		var pack = categoryFolder == '' ? null : Mods.getPack(categoryFolder);
		var name:String = pack != null && Std.isOfType(pack.name, String) ? pack.name : null;
		if(name == null || name.trim() == '') name = categoryFolder == '' ? 'Base Game' : categoryFolder;
		categoryNames.set(categoryFolder, name);
		return name;
	}

	function refreshCategoryDifficulties():Void
	{
		difficultyNames = allDifficultyNames;
		if(ClientPrefs.data.modCategorising)
			difficultyNames = allDifficultyNames.filter(diff ->
				Lambda.exists(difficultyLists.get(Paths.formatToSongPath(diff)),
					index -> !songs[index].randomSelection && songs[index].folder == categoryFolder));
		var preferred = ClientPrefs.data.modCategorising ? cursor.categoryDifficulties.get(categoryFolder) : null;
		if(preferred == null) preferred = cursor.difficulty;
		var fallback = difficultyNames[0];
		for(diff in difficultyNames)
		{
			if(Paths.formatToSongPath(diff) == preferred) {listDifficulty = diff; return;}
			if(diff.toLowerCase() == Difficulty.getDefault().toLowerCase()) fallback = diff;
		}
		listDifficulty = fallback;
	}

	function changeMod(change:Int):Void
	{
		if(!ClientPrefs.data.modCategorising || songTransition || player.playingMusic || modCategories.length < 2) return;
		categoryFolder = modCategories[FlxMath.wrap(modCategories.indexOf(categoryFolder) + change, 0, modCategories.length - 1)];
		refreshCategoryDifficulties();
		applySongFilter();
		restoreSelection();
		lerpSelected = selectionRow();
		holdTime = 0;
		changeSelection();
	}

	function restoreSelection():Void
	{
		var savedSong = cursor.selections.get(listKey());
		var fallback = visibleSongs[0];
		for(index in visibleSongs)
		{
			var key = songKey(songs[index]);
			if(key == savedSong)
			{
				curSelected = index;
				return;
			}
			if(key == cursor.song) fallback = index;
		}
		curSelected = fallback;
	}

	function buildDifficultyLists():Void
	{
		difficultyNames=[];difficultyLists=[];visibleSongs=[];
		var previousMod = Mods.currentModDirectory;
		for(i => song in songs)
		{
			if(song.randomSelection) continue;
			Mods.currentModDirectory = song.folder;
			Difficulty.loadFromWeek(WeekData.weeksLoaded.get(WeekData.weeksList[song.week]));
			var path = Paths.formatToSongPath(song.songName);
			var entry = backend.VSliceMods.getEntry(path);
			var available:Array<String> = null;
			#if sys
			if(entry != null)
				try {available = backend.vslice.ChartKeys.read(entry.chartPath);}
				catch(e:Dynamic) {available = []; trace('Could not read chart difficulties: ' + entry.chartPath + ': ' + e);}
			#end
			for(diff in Difficulty.list)
			{
				var key = Paths.formatToSongPath(diff);
				var suffix = key == 'normal' ? '' : '-' + key;
				var exists = entry != null ? available == null || Lambda.exists(available, d -> Paths.formatToSongPath(d) == key) :
					Paths.fileExists('data/$path/$path$suffix.json', TEXT);
				if(!exists) continue;
				var chartFile=entry!=null?entry.chartPath:Paths.getPath('data/$path/$path$suffix.json',TEXT);
				var declared:String=null;
				if(entry!=null)
				{
					var playData=entry.metadata.playData;
					declared=backend.vslice.Format.field(playData==null?null:playData.characters,'player','bf');
				}
				if(!playerFilter.matches(chartFile,song.folder,declared))continue;
				if(!difficultyLists.exists(key))
				{
					difficultyLists.set(key, []);
					difficultyNames.push(diff);
				}
				difficultyLists.get(key).push(i);
			}
		}
		Mods.currentModDirectory = previousMod;
		backend.FreeplayPlayerFilter.flush();
		// Drop unrelated songs before creating capsules, icons or preview assets.
		var allowed:Map<Int,Bool>=[];
		for(list in difficultyLists)for(index in list)allowed.set(index,true);
		var kept:Array<SongMetadata>=[];var remap:Map<Int,Int>=[];
		for(index=>song in songs)if(allowed.exists(index)||(song.randomSelection&&Lambda.count(allowed)>0))
		{remap.set(index,kept.length);kept.push(song);}
		for(key in difficultyLists.keys())difficultyLists.set(key,[for(index in difficultyLists.get(key))remap.get(index)]);
		songs = kept;
		var order = ['easy', 'normal', 'hard', 'erect', 'nightmare'];
		difficultyNames.sort(function(a, b) {
			var ai = order.indexOf(Paths.formatToSongPath(a)); var bi = order.indexOf(Paths.formatToSongPath(b));
			if(ai < 0) ai = order.length; if(bi < 0) bi = order.length;
			return ai == bi ? Reflect.compare(a.toLowerCase(), b.toLowerCase()) : ai - bi;
		});
		if(songs.length > 0 && songs[0].randomSelection)
			for(list in difficultyLists) list.insert(0, 0);
		if(difficultyNames.length == 0) return;
		allDifficultyNames = difficultyNames.copy();
		for(song in songs)
			if(!song.randomSelection && !modCategories.contains(song.folder)) modCategories.push(song.folder);
		categoryFolder = modCategories.contains(cursor.category) ? cursor.category : modCategories[0];
		refreshCategoryDifficulties();
		applySongFilter();
		restoreSelection();
	}

	var selector:FlxText;
	private var curSelected:Int = 0;
	var lerpSelected:Float = 0;
	var curDifficulty:Int = -1;

	var scoreBG:FlxSprite;
	var scoreText:FlxText;
	var diffText:FlxText;
	var lerpScore:Int = 0;
	var lerpRating:Float = 0;
	var intendedScore:Int = 0;
	var intendedRating:Float = 0;

	private var grpSongs:FlxTypedGroup<Alphabet>;
	var hSliceView:objects.freeplay.HSliceFreeplayView;
	static var officialSongMetadata:Dynamic;
	var songTransition:Bool = false;
	private var curPlaying:Bool = false;
	var previewSound:openfl.media.Sound;
	var previewDelay:Float = -1;
	var automaticPreviewKey:String = null;

	private var iconArray:Array<HealthIcon> = [];

	var bg:FlxSprite;
	var intendedColor:Int;
	var freeplayBGFiles:Array<String> = [];

	var missingTextBG:FlxSprite;
	var missingText:FlxText;

	var bottomString:String;
	var bottomText:FlxText;
	var bottomBG:FlxSprite;

	var player:MusicPlayer;

	var detailPanel:FlxSprite;
	var albumFrame:FlxSprite;
	var albumArt:FlxSprite;
	var classicIconX:Float;
	var classicRowCenter:Float;
	var classicRowSpacing:Float;
	var opponentPreview:Character;
	var opponentPreviewBaseScaleX:Float = 1;
	var opponentPreviewBaseScaleY:Float = 1;
	var selectedSongLabel:FlxText;
	var selectedWeekLabel:FlxText;
	var lastLayoutWidth:Int = -1;
	var lastLayoutHeight:Int = -1;

	override function create()
	{
		Mods.setDebugAllMods(false);
		if(FlxG.sound.music == null) FlxG.sound.playMusic(Paths.music('freakyMenu'), 0.7);
		PlayState.SONG = null;
		if(ClientPrefs.data.characterSelect)backend.PlayerRoster.refresh();
		playerFilter=new backend.FreeplayPlayerFilter();
		var scope = playerFilter.enabled && playerFilter.player != null ? 'player/' + playerFilter.player.key : 'all';
		cursor = cursors.get(scope);
		if(cursor == null)
		{
			cursor = {difficulty: '', filter: 'ALL', song: null, category: '', categoryDifficulties: [], selections: []};
			cursors.set(scope, cursor);
		}
		if(ClientPrefs.data.newFreeplay) listFilter = cursor.filter;
		
		persistentUpdate = true;
		PlayState.isStoryMode = false;
		WeekData.reloadWeekFiles(false);

		#if DISCORD_ALLOWED
		// Updating Discord Rich Presence
		DiscordClient.changePresence("In the Menus", null);
		#end

		if(WeekData.weeksList.length < 1)
		{
			FlxTransitionableState.skipNextTransIn = true;
			persistentUpdate = false;
			MusicBeatState.switchState(new states.ErrorState("NO WEEKS ADDED FOR FREEPLAY\n\nPress ACCEPT to go to the Week Editor Menu.\nPress BACK to return to Main Menu.",
				function() MusicBeatState.switchState(new states.editors.WeekEditorState()),
				function() MusicBeatState.switchState(new states.MainMenuState())));
			return;
		}

		for (i in 0...WeekData.weeksList.length)
		{
			if(weekIsLocked(WeekData.weeksList[i])) continue;

			var leWeek:WeekData = WeekData.weeksLoaded.get(WeekData.weeksList[i]);
			var leSongs:Array<String> = [];
			var leChars:Array<String> = [];

			for (j in 0...leWeek.songs.length)
			{
				leSongs.push(leWeek.songs[j][0]);
				leChars.push(leWeek.songs[j][1]);
			}

			WeekData.setDirectoryFromWeek(leWeek);
			for (song in leWeek.songs)
			{
				var colors:Array<Int> = song[2];
				if(colors == null || colors.length < 3)
				{
					colors = [146, 113, 253];
				}
				addSong(song[0], i, song[1], FlxColor.fromRGB(colors[0], colors[1], colors[2]), song[3]);
			}
		}
		if(ClientPrefs.data.newFreeplay && songs.length > 0)
		{
			var randomSong:SongMetadata = new SongMetadata('Random', songs[0].week, songs[0].songCharacter, 0xFFB8DDE8);
			randomSong.randomSelection = true;
			songs.insert(0, randomSong);
		}
		buildDifficultyLists();
		if(visibleSongs.length == 0)
		{
			var who=playerFilter.player;
			var filtering=playerFilter.enabled;
			var message=playerFilter.enabled?(who==null?'NO PLAYABLE CHARACTERS':'NO SONGS FOR '+who.name.toUpperCase())+
				'\nOnly charts with this character in the BF/player slot are shown.\nACCEPT: Choose a character   BACK: Main Menu':
				'No playable charts found.\nPress BACK to return to the main menu.';
			MusicBeatState.switchState(new states.ErrorState(message,
				function() MusicBeatState.switchState(filtering?new CharacterSelectState(true):new MainMenuState()), function() MusicBeatState.switchState(new MainMenuState())));
			return;
		}
		Mods.loadTopMod();

		bg = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.WHITE);
        bg.alpha = 0.42; bg.visible = !ClientPrefs.data.newFreeplay;
        if(!ClientPrefs.data.newFreeplay) loadRandomFreeplayBackground();
        add(bg);
        grpSongs = new FlxTypedGroup<Alphabet>();
        if(ClientPrefs.data.newFreeplay)
        {
            hSliceView = new objects.freeplay.HSliceFreeplayView(this);
            add(hSliceView);
        }
        else
        {
            createDetailPresentation();
            add(grpSongs);
            for(i in 0...songs.length)
            {
                var item = new Alphabet(0, 0, songs[i].displayName, true);
                item.visible = item.active = item.isMenuItem = false;
                grpSongs.add(item);
                Mods.currentModDirectory = songs[i].folder;
                var icon = new HealthIcon(songs[i].songCharacter);
                icon.autoAdjustOffset = false;
                icon.visible = icon.active = false;
                iconArray.push(icon); add(icon);
            }
        }
        WeekData.setDirectoryFromWeek();

		scoreText = new FlxText(FlxG.width * 0.7, 5, 0, "", 32);
		scoreText.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, RIGHT);

		scoreBG = new FlxSprite(scoreText.x - 6, 0).makeGraphic(1, 66, 0xFF000000);
		scoreBG.alpha = 0.6;
		add(scoreBG);

		diffText = new FlxText(scoreText.x, scoreText.y + 36, 0, "", 24);
		diffText.font = scoreText.font;
		add(diffText);

		add(scoreText);

		categoryText = new FlxText(0, 8, 0, '', 32);
		categoryText.setFormat(Paths.font('vcr.ttf'), 32, FlxColor.WHITE, LEFT, OUTLINE, FlxColor.BLACK);
		categoryText.scrollFactor.set();
		add(categoryText);
		previousModText = new FlxText(0, 0, 32, 'Q', 24);
		nextModText = new FlxText(0, 0, 32, 'E', 24);
		for(label in [previousModText, nextModText])
		{
			label.setFormat(Paths.font('vcr.ttf'), 24, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
			label.borderSize = 2;
			label.scrollFactor.set();
			add(label);
		}


		missingTextBG = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
		missingTextBG.alpha = 0.6;
		missingTextBG.visible = false;
		add(missingTextBG);
		
		missingText = new FlxText(50, 0, FlxG.width - 100, '', 24);
		missingText.setFormat(Paths.font("vcr.ttf"), 24, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		missingText.scrollFactor.set();
		missingText.visible = false;
		add(missingText);

		if(curSelected >= songs.length) curSelected = 0;
		bg.color = songs[curSelected].color;
		intendedColor = bg.color;
		lerpSelected = selectionRow();

		bottomBG = new FlxSprite(0, FlxG.height - 26).makeGraphic(FlxG.width, 26, 0xFF000000);
		bottomBG.alpha = 0.6;
		add(bottomBG);

		var leText:String = Language.getPhrase("freeplay_tip", "Press SPACE to listen to the Song / Press CTRL to open the Gameplay Changers Menu / Press RESET to Reset your Score and Accuracy.");
		bottomString = leText;
		var size:Int = 16;
		bottomText = new FlxText(bottomBG.x, bottomBG.y + 4, FlxG.width, leText, size);
		bottomText.setFormat(Paths.font("vcr.ttf"), size, FlxColor.WHITE, CENTER);
		bottomText.scrollFactor.set();
		add(bottomText);
		
		player = new MusicPlayer(this);
		add(player);
		
		layoutFreeplay();
		changeSelection(0, false);
		updateTexts();
		super.create();
	}

	function createDetailPresentation():Void
	{
		detailPanel = new FlxSprite().makeGraphic(1, 1, 0xD9111729);
		add(detailPanel);

		albumFrame = new FlxSprite().makeGraphic(1, 1, FlxColor.WHITE);
		add(albumFrame);
		albumArt = new FlxSprite();
		add(albumArt);

		selectedSongLabel = new FlxText(0, 0, 0, '', 26);
		selectedSongLabel.setFormat(Paths.font('vcr.ttf'), 26, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, 0xFF050712);
		add(selectedSongLabel);
		selectedWeekLabel = new FlxText(0, 0, 0, '', 16);
		selectedWeekLabel.setFormat(Paths.font('vcr.ttf'), 16, 0xFFE1E9FF, CENTER);
		add(selectedWeekLabel);
	}

	function getFreeplayMetadata(song:SongMetadata):Dynamic
	{
		var oldMod = Mods.currentModDirectory;
		Mods.currentModDirectory = song.folder;
		var entry = backend.VSliceMods.getEntry(Paths.formatToSongPath(song.songName));
		Mods.currentModDirectory = oldMod;
		if(song.randomSelection) return null;
		if(entry != null)
		{
			var data = entry.metadata;
			var changes:Array<Dynamic> = data.timeChanges == null ? [] : cast data.timeChanges;
			return {album: data.playData == null ? null : data.playData.album, bpm: changes.length > 0 ? changes[0].bpm : null, ratings: data.playData == null ? null : data.playData.ratings};
		}
		if(song.folder != '' && !song.randomSelection) return null;
		if(officialSongMetadata == null)
		{
			var path = Paths.getPath('data/freeplay/official-songs.json', TEXT, null, false);
			try
			{
				#if sys
				if(FileSystem.exists(path)) officialSongMetadata = Json.parse(File.getContent(path));
				#else
				if(Assets.exists(path)) officialSongMetadata = Json.parse(Assets.getText(path));
				#end
			}
			catch(e:Dynamic) trace('Could not read freeplay song metadata: ' + e);
			if(officialSongMetadata == null) officialSongMetadata = {};
		}
		var name = song.randomSelection ? 'tutorial' : Paths.formatToSongPath(song.songName);
		return Reflect.field(officialSongMetadata, name);
	}

    function layoutFreeplay():Void
    {
        lastLayoutWidth = FlxG.width; lastLayoutHeight = FlxG.height;
        if(hSliceView != null)
        {
            hSliceView.layout();
            scoreText.visible = scoreBG.visible = diffText.visible = false;
            bottomBG.visible = bottomText.visible = player.playingMusic;
            layoutCategoryNavigation();
            return;
        }
        var currentColor = bg.color;
        bg.makeGraphic(FlxG.width, FlxG.height, FlxColor.WHITE); bg.color = currentColor;
        var panelWidth = Std.int(Math.min(480, FlxG.width * 0.34));
        var margin = Math.max(8, FlxG.width * 0.025);
        var panelX = FlxG.width - panelWidth - margin;
        var panelY = Math.max(72, FlxG.height * 0.16);
        var panelHeight = Std.int(Math.max(1, FlxG.height - panelY - 42));
        detailPanel.makeGraphic(panelWidth, panelHeight, 0xD9111729); detailPanel.setPosition(panelX, panelY);
        var coverSize = Std.int(Math.max(1, Math.min(panelWidth - 30, FlxG.height * 0.20)));
        albumFrame.makeGraphic(coverSize + 10, coverSize + 10, FlxColor.WHITE);
        albumFrame.setPosition(panelX + (panelWidth - albumFrame.width) / 2, panelY + 20);
        selectedSongLabel.setPosition(panelX + 12, albumFrame.y + albumFrame.height + 12); selectedSongLabel.fieldWidth = panelWidth - 24;
        selectedWeekLabel.x = panelX + 12; selectedWeekLabel.fieldWidth = panelWidth - 24;

        var iconSize = Math.min(64, Math.min(FlxG.width * 0.10, FlxG.height * 0.10));
        classicIconX = margin + iconSize / 2;
        classicRowCenter = FlxG.height * 0.49;
        classicRowSpacing = FlxMath.bound(FlxG.height * 0.13, 36, 112);
        var titleX = margin + iconSize + 16;
        var titleWidth = Math.max(1, panelX - titleX - margin);
        for(i => item in grpSongs.members)
        {
            item.setScale(1);
            var left = 0.0, right = 0.0, top = 0.0, bottom = 0.0;
            for(letter in item.letters)
            {
                var x = letter.x - item.x - letter.offset.x;
                var y = letter.y - item.y - letter.offset.y;
                left = Math.min(left, x);
                right = Math.max(right, x + letter.frameWidth);
                top = Math.min(top, y);
                bottom = Math.max(bottom, y + letter.frameHeight);
            }
            var fit = Math.min(1, Math.min(titleWidth / Math.max(1, right - left), (classicRowSpacing - 8) / Math.max(1, bottom - top)));
            item.setScale(fit);
            item.startPosition.set(titleX - left * fit, -(top + bottom) * fit / 2);

            var icon = iconArray[i];
            icon.scale.set(iconSize / Math.max(icon.frameWidth, icon.frameHeight), iconSize / Math.max(icon.frameWidth, icon.frameHeight));
            icon.updateHitbox();
        }
        positionHighscore();
        bottomBG.setPosition(0, FlxG.height - bottomBG.height); bottomBG.scale.x = FlxG.width;
        bottomText.y = bottomBG.y + 4; bottomText.fieldWidth = FlxG.width;
        layoutDetailContent();
    }

	function layoutDetailContent():Void
	{
		if(albumArt.graphic != null)
		{
			var fit = (albumFrame.width - 10) / Math.max(albumArt.frameWidth, albumArt.frameHeight);
			albumArt.scale.set(fit, fit);
			albumArt.updateHitbox();
			albumArt.setPosition(albumFrame.x + (albumFrame.width - albumArt.width) * 0.5,
				albumFrame.y + (albumFrame.height - albumArt.height) * 0.5);
		}
		selectedWeekLabel.y = selectedSongLabel.y + selectedSongLabel.height + 5;
		layoutOpponentPreview();
	}

	function layoutOpponentPreview():Void
	{
		if(opponentPreview == null || detailPanel == null) return;
		var preview = opponentPreview;
		var bottom = detailPanel.y + detailPanel.height - 16;
		var availableHeight = bottom - (selectedWeekLabel.y + selectedWeekLabel.height + 12);
		preview.visible = availableHeight > 0 && !preview.missingCharacter && !preview.isAnimationNull();
		if(!preview.visible) return;

		var width:Float = preview.frameWidth;
		var height:Float = preview.frameHeight;
		var left:Float = 0;
		var top:Float = 0;
		#if flxanimate
		if(preview.isAnimateAtlas && !preview.isVSlice)
		{
			var bounds = preview.atlas.measureAnimationBounds();
			width = bounds.width;
			height = bounds.height;
			left = preview.flipX ? preview.atlas.width - bounds.right : bounds.x;
			top = bounds.y;
		}
		#end
		var fit = Math.min(1, Math.min((detailPanel.width - 28) / Math.max(1, width * opponentPreviewBaseScaleX),
			availableHeight / Math.max(1, height * opponentPreviewBaseScaleY)));
		preview.scale.set(opponentPreviewBaseScaleX * fit, opponentPreviewBaseScaleY * fit);
		preview.updateHitbox();
		preview.origin.set();
		preview.offset.set();
		preview.setPosition(detailPanel.x + (detailPanel.width - width * preview.scale.x) * 0.5 - left * preview.scale.x,
			bottom - (height + top) * preview.scale.y);
	}

    function refreshDetailPresentation():Void
    {
        if(songs.length == 0) return;
        if(hSliceView != null) {hSliceView.refresh(); return;}
        var song = songs[curSelected];
        var week = WeekData.weeksLoaded.get(WeekData.weeksList[song.week]);
        selectedSongLabel.text = song.displayName.toUpperCase();
        selectedWeekLabel.text = week != null ? 'WEEK ' + (song.week + 1) + '  •  ' + week.weekName.toUpperCase() : 'WEEK ' + (song.week + 1);
        if(opponentPreview != null)
        {
            var graphics = #if flxanimate opponentPreview.getAtlasGraphics() #else [] #end;
            graphics.push(opponentPreview.graphic); remove(opponentPreview, true); opponentPreview.destroy();
            opponentPreview = null;
            for(graphic in graphics) Paths.releasePreviewGraphic(graphic);
        }
        if(ClientPrefs.data.freeplayCharacterArt)
        {
            opponentPreview = new Character(0, 0, song.songCharacter, false, true);
            opponentPreviewBaseScaleX = opponentPreview.scale.x; opponentPreviewBaseScaleY = opponentPreview.scale.y;
            opponentPreview.scrollFactor.set(); add(opponentPreview);
        }
        var coverPaths = week == null ? [] : ['freeplay/covers/' + Paths.formatToSongPath(week.assetName)];
        coverPaths.push('freeplay/covers/week' + (song.week + 1));
        var data = getFreeplayMetadata(song);
        var album:String = data == null ? null : data.album;
        if(album != null && ~/^[a-zA-Z0-9_-]+$/.match(album))
            coverPaths.push('freeplay/vslice/albums/' + album);
        var cover = Lambda.find(coverPaths, key -> Paths.fileExists('images/' + key + '.png', IMAGE));
        if(cover != null) albumArt.loadGraphic(Paths.image(cover));
        else
        {
            var icon = iconArray[curSelected];
            albumArt.frames = icon.frames;
            albumArt.frame = icon.frame;
        }
        albumFrame.color = FlxColor.interpolate(song.color, FlxColor.WHITE, 0.45);
        layoutDetailContent();
    }

    function favoriteKey(song:SongMetadata):String return song.folder + '/' + Paths.formatToSongPath(song.songName);
    function isFavorite(song:SongMetadata):Bool return ClientPrefs.data.freeplayFavorites != null && ClientPrefs.data.freeplayFavorites.contains(favoriteKey(song));

    function difficultyIndex(song:SongMetadata):Int
    {
        var week = WeekData.weeksLoaded.get(WeekData.weeksList[song.week]);
        var names = week != null && week.difficulties != null && week.difficulties.trim() != '' ? week.difficulties.split(',') : Difficulty.defaultList;
        for(i => name in names) if(Paths.formatToSongPath(name.trim()) == Paths.formatToSongPath(listDifficulty)) return i;
        return 0;
    }

    function songDifficultyRating(song:SongMetadata):Int
    {
        var data = getFreeplayMetadata(song);
        if(data == null || data.ratings == null || listDifficulty == null) return 0;
        var rating = Reflect.field(data.ratings, Paths.formatToSongPath(listDifficulty));
        if(rating == null) rating = Reflect.field(data.ratings, listDifficulty);
        return rating == null ? 0 : Std.int(backend.vslice.Format.number(rating));
    }

    function applySongFilter():Void
    {
        visibleSongs = difficultyLists.get(Paths.formatToSongPath(listDifficulty)).copy();
        if(ClientPrefs.data.modCategorising)
            visibleSongs = visibleSongs.filter(index -> songs[index].randomSelection || songs[index].folder == categoryFolder);
        if(listFilter != 'ALL') visibleSongs = visibleSongs.filter(function(index) {
            var song = songs[index];
            if(song.randomSelection) return true;
            if(listFilter == 'fav') return isFavorite(song);
            if(listFilter == '#') return !~/^[a-z]/i.match(song.displayName);
            return new EReg('^[' + listFilter + ']', 'i').match(song.displayName);
        });
    }

    function changeFilter(change:Int):Void
    {
        hSliceView.changeFilter(change);
        listFilter = objects.freeplay.HSliceFreeplayView.filters[hSliceView.filterIndex];
        cursor.filter = listFilter;
        applySongFilter();
        restoreSelection();
        lerpSelected = selectionRow();
        changeSelection();
    }

	function loadRandomFreeplayBackground()
	{
		freeplayBGFiles = [];

		#if MODS_ALLOWED
		var bgPath:String = Paths.getPath('images/freeplaybgs', TEXT);

		if(FileSystem.exists(bgPath) && FileSystem.isDirectory(bgPath))
		{
			for(file in FileSystem.readDirectory(bgPath))
			{
				var lower:String = file.toLowerCase();

				if(lower.endsWith('.png') || lower.endsWith('.jpg') || lower.endsWith('.jpeg'))
				{
					freeplayBGFiles.push(file);
				}
			}
		}
		#end

		if(freeplayBGFiles.length == 0)
		{
			// Fall back to the normal Freeplay background if the folder is
			// missing or contains no supported images.
			var fallback:FlxSprite = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
			fallback.antialiasing = ClientPrefs.data.antialiasing;
			add(fallback);
			fallback.screenCenter();
			return;
		}

		var chosen:String = freeplayBGFiles[FlxG.random.int(0, freeplayBGFiles.length - 1)];
		var extension:Int = chosen.lastIndexOf('.');
		var imageName:String = (extension > 0) ? chosen.substring(0, extension) : chosen;

		var randomBG:FlxSprite = new FlxSprite().loadGraphic(Paths.image('freeplaybgs/' + imageName));
		randomBG.antialiasing = ClientPrefs.data.antialiasing;

		if(randomBG.width > 0 && randomBG.height > 0)
		{
			var scaleX:Float = FlxG.width / randomBG.width;
			var scaleY:Float = FlxG.height / randomBG.height;
			var scale:Float = Math.max(scaleX, scaleY);

			randomBG.setGraphicSize(
				Std.int(randomBG.width * scale),
				Std.int(randomBG.height * scale)
			);
			randomBG.updateHitbox();
			randomBG.screenCenter();
		}

		add(randomBG);
	}

	override function closeSubState()
	{
		changeSelection(0, false);
		persistentUpdate = true;
		super.closeSubState();
	}

	public function addSong(songName:String, weekNum:Int, songCharacter:String, color:Int, ?displayName:String)
	{
		var entry = new SongMetadata(songName, weekNum, songCharacter, color);
		if(displayName != null && displayName.trim() != '') entry.displayName = displayName;
		songs.push(entry);
	}

	function weekIsLocked(name:String):Bool
	{
		var leWeek:WeekData = WeekData.weeksLoaded.get(name);
		return (!leWeek.startUnlocked && leWeek.weekBefore.length > 0 && (!StoryMenuState.weekCompleted.exists(leWeek.weekBefore) || !StoryMenuState.weekCompleted.get(leWeek.weekBefore)));
	}

	var instPlaying:Int = -1;
	public static var vocals:FlxSound = null;
	public static var opponentVocals:FlxSound = null;
	var holdTime:Float = 0;

	var stopMusicPlay:Bool = false;
	override function update(elapsed:Float)
	{
		if(songTransition) {super.update(elapsed); return;}
		if(hSliceView != null) bottomBG.visible = bottomText.visible = player.playingMusic;
		if(WeekData.weeksList.length < 1 || visibleSongs.length == 0)
			return;
		if(lastLayoutWidth != FlxG.width || lastLayoutHeight != FlxG.height)
			layoutFreeplay();

		if (FlxG.sound.music.volume < 0.7)
			FlxG.sound.music.volume += 0.5 * elapsed;

		lerpScore = Math.floor(FlxMath.lerp(intendedScore, lerpScore, Math.exp(-elapsed * 24)));
		lerpRating = FlxMath.lerp(intendedRating, lerpRating, Math.exp(-elapsed * 12));

		if (Math.abs(lerpScore - intendedScore) <= 10)
			lerpScore = intendedScore;
		if (Math.abs(lerpRating - intendedRating) <= 0.01)
			lerpRating = intendedRating;

		var ratingSplit:Array<String> = Std.string(CoolUtil.floorDecimal(lerpRating * 100, 2)).split('.');
		if(ratingSplit.length < 2) //No decimals, add an empty space
			ratingSplit.push('');
		
		while(ratingSplit[1].length < 2) //Less than 2 decimals in it, add decimals then
			ratingSplit[1] += '0';

		var shiftMult:Int = 1;
		if(FlxG.keys.pressed.SHIFT) shiftMult = 3;

		if (!player.playingMusic)
		{
                if(hSliceView != null) hSliceView.displayScore(lerpScore, lerpRating);
				else scoreText.text = Language.getPhrase('personal_best', 'PERSONAL BEST: {1} ({2}%)', [lerpScore, ratingSplit.join('.')]);
			positionHighscore();

			if(ClientPrefs.data.modCategorising && (hSliceView == null || hSliceView.ready))
			{
				if(FlxG.keys.justPressed.Q || FlxG.keys.justPressed.E)
					changeMod(FlxG.keys.justPressed.Q ? -1 : 1);
				else if(FlxG.mouse.justPressed)
				{
					if(FlxG.mouse.overlaps(previousModText)) changeMod(-1);
					else if(FlxG.mouse.overlaps(nextModText)) changeMod(1);
				}
			}
			
            if(hSliceView != null && hSliceView.ready)
            {
                if(!ClientPrefs.data.modCategorising && (FlxG.keys.justPressed.Q || FlxG.keys.justPressed.E))
                {
                    changeFilter(FlxG.keys.justPressed.Q ? -1 : 1);
                }
                if(FlxG.keys.justPressed.F && !songs[curSelected].randomSelection)
                {
                    if(ClientPrefs.data.freeplayFavorites == null) ClientPrefs.data.freeplayFavorites = [];
                    var key = favoriteKey(songs[curSelected]);
                    if(!ClientPrefs.data.freeplayFavorites.remove(key)) ClientPrefs.data.freeplayFavorites.push(key);
                    ClientPrefs.saveSettings();
                    applySongFilter();
                    if(!visibleSongs.contains(curSelected)) restoreSelection();
                    changeSelection(0, false);
                }
            }
			if(visibleSongs.length > 1)
			{
				if(FlxG.keys.justPressed.HOME)
				{
					changeSelection(-selectionRow());
					holdTime = 0;	
				}
				else if(FlxG.keys.justPressed.END)
				{
					changeSelection(visibleSongs.length - 1 - selectionRow());
					holdTime = 0;	
				}
				if (controls.UI_UP_P)
				{
					changeSelection(-shiftMult);
					holdTime = 0;
				}
				if (controls.UI_DOWN_P)
				{
					changeSelection(shiftMult);
					holdTime = 0;
				}

				if(controls.UI_DOWN || controls.UI_UP)
				{
					var checkLastHold:Int = Math.floor((holdTime - 0.5) * 10);
					holdTime += elapsed;
					var checkNewHold:Int = Math.floor((holdTime - 0.5) * 10);

					if(holdTime > 0.5 && checkNewHold - checkLastHold > 0)
						changeSelection((checkNewHold - checkLastHold) * (controls.UI_UP ? -shiftMult : shiftMult));
				}

				if(FlxG.mouse.wheel != 0)
				{
					FlxG.sound.play(Paths.sound('scrollMenu'), 0.2);
					changeSelection(-shiftMult * FlxG.mouse.wheel, false);
				}
			}

			if (controls.UI_LEFT_P)
			{
				changeDiff(-1);
				_updateSongLastDifficulty();
			}
			else if (controls.UI_RIGHT_P)
			{
				changeDiff(1);
				_updateSongLastDifficulty();
			}
		}

		if (controls.BACK)
		{
			if (player.playingMusic)
			{
				FlxG.sound.music.stop();
				destroyFreeplayVocals();
				FlxG.sound.music.volume = 0;
				instPlaying = -1;

				player.playingMusic = false;
				player.switchPlayMusic();

				FlxG.sound.playMusic(Paths.music('freakyMenu'), 0);
				FlxTween.tween(FlxG.sound.music, {volume: 1}, 1);
			}
			else 
			{
				persistentUpdate = false;
				if(automaticPreviewKey != null) FlxG.sound.playMusic(Paths.music('freakyMenu'));
				FlxG.sound.play(Paths.sound('cancelMenu'));
				MusicBeatState.switchState(new MainMenuState());
			}
		}
		// if(FlxG.keys.justPressed.TAB && !player.playingMusic)
		// {
		// 	openSubState(new PlayerChangerSubState_rfeeiu());
		// }
		if(FlxG.keys.justPressed.CONTROL && !player.playingMusic)
		{
			persistentUpdate = false;
			openSubState(new GameplayChangersSubstate());
		}
		else if(FlxG.keys.justPressed.SPACE)
		{
			previewDelay = -1;
			if(instPlaying != curSelected && !player.playingMusic)
			{
				Mods.currentModDirectory = songs[curSelected].folder;

				var songFolder:String = Paths.formatToSongPath(songs[curSelected].songName);
				var customInstPath:String = 'songs/' + songFolder + '/inst.ogg';
				var vsliceInst = backend.VSliceMods.audio(songFolder, null);
				if(vsliceInst != null) customInstPath = vsliceInst + '.' + Paths.SOUND_EXT;

				if(Paths.fileExists(customInstPath, SOUND))
				{
					destroyFreeplayVocals();
					FlxG.sound.music.volume = 0;

					var previewPath:String = Paths.getPath(customInstPath, SOUND);
					FlxG.sound.playMusic(previewPath, 0.8);
					releaseAutomaticPreview();
					FlxG.sound.music.pause();

					instPlaying = curSelected;

					player.playingMusic = true;
					player.curTime = 0;
					player.switchPlayMusic();
					player.pauseOrResume(true);
				}
				else
				{
					instPlaying = -1;
				}
			}
			else if(instPlaying == curSelected && player.playingMusic)
			{
				player.pauseOrResume(!player.playing);
			}
		}
        else if(controls.ACCEPT && !player.playingMusic) requestPlay();
		else if(controls.RESET && !player.playingMusic)
		{
			persistentUpdate = false;
			openSubState(new ResetScoreSubState(songs[curSelected].songName, curDifficulty, songs[curSelected].songCharacter));
			FlxG.sound.play(Paths.sound('scrollMenu'));
		}
		else if(controls.PLRSEL && !player.playingMusic && ClientPrefs.data.characterSelect)
		{
			destroyFreeplayVocals();
			MusicBeatState.switchState(new CharacterSelectState());
			return;
		}

		if(previewDelay >= 0 && persistentUpdate && !player.playingMusic)
		{
			previewDelay -= elapsed;
			if(previewDelay < 0) playAutomaticPreview();
		}
		updateTexts(elapsed);
		super.update(elapsed);
	}

    function requestPlay():Void
    {
        if(songTransition || player.playingMusic || (hSliceView != null && !hSliceView.ready)) return;
        if(songs[curSelected].randomSelection)
        {
            if(visibleSongs.length <= 1) return;
            changeSelection(FlxG.random.int(1, visibleSongs.length - 1) - selectionRow(), false);
        }
        songTransition = true; previewDelay = -1;
        if(hSliceView != null)
        {
            hSliceView.confirm(); FlxG.sound.play(Paths.sound('confirmMenu'));
            new FlxTimer().start(hSliceView.confirmDelay, function(_) loadSelectedSong());
        }
        else loadSelectedSong();
    }

    function loadSelectedSong():Void
    {
        persistentUpdate = false;
			var songLowercase:String = Paths.formatToSongPath(songs[curSelected].songName);
			var poop:String = Highscore.formatSong(songLowercase, curDifficulty);

			try
			{
				Song.loadFromJson(poop, songLowercase);
				PlayState.isStoryMode = false;
				PlayState.storyDifficulty = curDifficulty;

				trace('CURRENT WEEK: ' + WeekData.getWeekFileName());
			}
			catch(e:haxe.Exception)
			{
				trace('ERROR! ${e.message}');

				var loadedFallback:Bool = (playerFilter == null || !playerFilter.enabled) && backend.VSliceMods.getEntry(songLowercase) == null && e.message != null && e.message.contains('Missing song chart') && loadFirstAvailableFallbackChart();

				if(!loadedFallback)
				{
					var errorStr:String = e.message;
					if(errorStr.contains('There is no TEXT asset with an ID of')) errorStr = 'Missing file: ' + errorStr.substring(errorStr.indexOf(songLowercase), errorStr.length-1); //Missing chart
					else errorStr += '\n\n' + e.stack;

					missingText.text = 'ERROR WHILE LOADING CHART:\n$errorStr';
					missingText.screenCenter(Y);
					missingText.visible = true;
					missingTextBG.visible = true;
					FlxG.sound.play(Paths.sound('cancelMenu'));

					songTransition = false; persistentUpdate = true;
                    if(hSliceView != null) hSliceView.cancelConfirm();
					return;
				}
			}

			@:privateAccess
			if(PlayState._lastLoadedModDirectory != Mods.currentModDirectory)
			{
				trace('CHANGED MOD DIRECTORY, RELOADING STUFF');
				Paths.freeGraphicsFromMemory();
			}
			LoadingState.prepareToSong();
			LoadingState.loadAndSwitchState(new PlayState());
			#if !SHOW_LOADING_SCREEN FlxG.sound.music.stop(); #end
			stopMusicPlay = true;

			destroyFreeplayVocals();
			#if (MODS_ALLOWED && DISCORD_ALLOWED)
			DiscordClient.loadModRPC();
			#end
    }

	function loadFirstAvailableFallbackChart():Bool
	{
		var selectedDifficulty:String = Difficulty.getString(curDifficulty, false);
		for (weekIndex in 0...WeekData.weeksList.length)
		{
			var fallbackWeek:WeekData = WeekData.weeksLoaded.get(WeekData.weeksList[weekIndex]);
			if(fallbackWeek == null || fallbackWeek.songs == null || fallbackWeek.songs.length == 0) continue;

			PlayState.storyWeek = weekIndex;
			WeekData.setDirectoryFromWeek(fallbackWeek);
			Difficulty.loadFromWeek(fallbackWeek);

			var difficultyIndices:Array<Int> = [];
			var preferredDifficulty:Int = Difficulty.list.indexOf(selectedDifficulty);
			if(preferredDifficulty < 0) preferredDifficulty = Difficulty.list.indexOf(Difficulty.getDefault());
			if(preferredDifficulty >= 0) difficultyIndices.push(preferredDifficulty);
			for (difficultyIndex in 0...Difficulty.list.length)
				if(!difficultyIndices.contains(difficultyIndex)) difficultyIndices.push(difficultyIndex);

			for (weekSong in fallbackWeek.songs)
			{
				if(weekSong == null || weekSong.length == 0) continue;
				var fallbackPath:String = Paths.formatToSongPath(Std.string(weekSong[0]));
				for (difficultyIndex in difficultyIndices)
				{
					try
					{
						Song.loadFromJson(Highscore.formatSong(fallbackPath, difficultyIndex), fallbackPath);
						PlayState.isStoryMode = false;
						PlayState.storyDifficulty = difficultyIndex;
						curDifficulty = difficultyIndex;
						return true;
					}
					catch(fallbackError:Dynamic) {}
				}
			}
		}

		PlayState.storyWeek = songs[curSelected].week;
		Mods.currentModDirectory = songs[curSelected].folder;
		Difficulty.loadFromWeek();
		return false;
	}
	
	function getVocalFromCharacter(char:String)
	{
		try
		{
			var path:String = Paths.getPath('characters/$char.json', TEXT);
			#if MODS_ALLOWED
			var character:Dynamic = Json.parse(File.getContent(path));
			#else
			var character:Dynamic = Json.parse(Assets.getText(path));
			#end
			return character.vocals_file;
		}
		catch (e:Dynamic) {}
		return null;
	}

	public static function destroyFreeplayVocals() {
		if(vocals != null) vocals.stop();
		vocals = FlxDestroyUtil.destroy(vocals);

		if(opponentVocals != null) opponentVocals.stop();
		opponentVocals = FlxDestroyUtil.destroy(opponentVocals);
	}

	function changeDiff(change:Int = 0)
	{
		if(player == null || player.playingMusic || difficultyNames.length == 0) return;
		var index = difficultyNames.indexOf(listDifficulty);
		listDifficulty = difficultyNames[FlxMath.wrap(index + change, 0, difficultyNames.length - 1)];
		applySongFilter();
		restoreSelection();
		lerpSelected = selectionRow();
		changeSelection(0, change != 0);
	}

	function changeSelection(change:Int = 0, playSound:Bool = true)
	{
		if(player == null || player.playingMusic || visibleSongs.length == 0) return;
		curSelected = visibleSongs[FlxMath.wrap(selectionRow() + change, 0, visibleSongs.length - 1)];
		cursor.song = songKey(songs[curSelected]);
		cursor.difficulty = Paths.formatToSongPath(listDifficulty);
		cursor.selections.set(listKey(), cursor.song);
		if(ClientPrefs.data.modCategorising)
		{
			cursor.category = categoryFolder;
			cursor.categoryDifficulties.set(categoryFolder, cursor.difficulty);
		}
		if(playSound) FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
		var newColor:Int = songs[curSelected].color;
		if(newColor != intendedColor)
		{
			intendedColor = newColor;
			if(!ClientPrefs.data.newFreeplay)
			{
				FlxTween.cancelTweensOf(bg);
				FlxTween.color(bg, 1, bg.color, intendedColor);
			}
		}
		for(num => item in grpSongs.members)
		{
			item.alpha = num == curSelected ? 1 : 0.6;
			iconArray[num].alpha = item.alpha;
		}
		Mods.currentModDirectory = songs[curSelected].folder;
		PlayState.storyWeek = songs[curSelected].week;
		Difficulty.loadFromWeek();
		curDifficulty = 0;
		for(i => diff in Difficulty.list)
			if(Paths.formatToSongPath(diff) == Paths.formatToSongPath(listDifficulty)) curDifficulty = i;
		#if !switch
		intendedScore = songs[curSelected].randomSelection ? 0 : Highscore.getScore(songs[curSelected].songName, curDifficulty);
		intendedRating = songs[curSelected].randomSelection ? 0 : Highscore.getRating(songs[curSelected].songName, curDifficulty);
		#end
		var displayDiff = Language.getPhrase('difficulty_' + listDifficulty, listDifficulty);
		diffText.text = difficultyNames.length > 1 ? '< ' + displayDiff.toUpperCase() + ' >' : displayDiff.toUpperCase();
		missingText.visible = missingTextBG.visible = false;
		_updateSongLastDifficulty();
		refreshDetailPresentation();
		positionHighscore();
		if(ClientPrefs.data.newFreeplay && ClientPrefs.data.autoSongPreviews) previewDelay = 0.18;
	}

	function releaseAutomaticPreview():Void
	{
		if(previewSound != null) previewSound.close();
		previewSound = null;
		automaticPreviewKey = null;
	}

	function playAutomaticPreview():Void
	{
		if(!ClientPrefs.data.autoSongPreviews || songs.length == 0) return;
		var song = songs[curSelected];
		if(song.randomSelection) return;
		var name = Paths.formatToSongPath(song.songName);
		var key = backend.VSliceMods.audio(name, null);
		var parent:String = null;
		if(key == null) {key = name + '/Inst'; parent = 'songs';}
		if(!Paths.fileExists(key + '.' + Paths.SOUND_EXT, SOUND, false, parent)) return;
		var path = Paths.getPath(key + '.' + Paths.SOUND_EXT, SOUND, parent);
		if(path == automaticPreviewKey) return;
		try
		{
			var sound = #if sys openfl.media.Sound.fromFile(path) #else openfl.Assets.getSound(path, false) #end;
			if(sound == null) return;
			FlxG.sound.playMusic(sound, 0.7, true);
			releaseAutomaticPreview();
			#if sys previewSound = sound; #end
			automaticPreviewKey = path;
		}
		catch(e:Dynamic) trace('Could not load freeplay instrumental: ' + e);
	}

	inline private function _updateSongLastDifficulty()
		songs[curSelected].lastDifficulty = Difficulty.getString(curDifficulty, false);

	private function positionHighscore()
	{
        if(hSliceView != null)
        {
            scoreText.visible = scoreBG.visible = diffText.visible = false;
            bottomBG.visible = bottomText.visible = player != null && player.playingMusic;
            layoutCategoryNavigation();
            return;
        }
		scoreText.x = FlxG.width - scoreText.width - 6;
		scoreBG.scale.x = FlxG.width - scoreText.x + 6;
		scoreBG.x = FlxG.width - (scoreBG.scale.x / 2);
		diffText.x = Std.int(scoreBG.x + (scoreBG.width / 2));
		diffText.x -= diffText.width / 2;
		layoutCategoryNavigation();
	}

	function layoutCategoryNavigation():Void
	{
		if(categoryText == null) return;
		categoryText.visible = previousModText.visible = nextModText.visible = ClientPrefs.data.modCategorising;
		if(!ClientPrefs.data.modCategorising) return;
		categoryText.x = Main.fpsVar != null && Main.fpsVar.visible ? Math.max(260, Main.fpsVar.x + Main.fpsVar.width + 14) : 12;
		var name = categoryName();
		var availableWidth = Math.max(80, (hSliceView == null ? scoreText.x - 16 : FlxG.width - 12) - categoryText.x);
		if(categoryText.text != name || categoryText.fieldWidth != availableWidth)
		{
			categoryText.text = name;
			categoryText.fieldWidth = availableWidth;
			categoryText.wordWrap = false;
			categoryText.size = 32;
			if(categoryText.textField.textWidth > availableWidth - 8)
				categoryText.size = Std.int(Math.max(14, 32 * (availableWidth - 8) / categoryText.textField.textWidth));
		}
		if(hSliceView == null)
		{
			previousModText.setPosition(diffText.x - 42, diffText.y);
			nextModText.setPosition(Math.min(FlxG.width - 38, diffText.x + diffText.width + 10), diffText.y);
		}
		else
		{
			previousModText.setPosition(hSliceView.x + 28, hSliceView.y + 174);
			nextModText.setPosition(hSliceView.x + 340, hSliceView.y + 174);
		}
		previousModText.alpha = nextModText.alpha = modCategories.length > 1 ? 1 : 0.4;
	}

	var _drawDistance:Int = 4;
	var _lastVisibles:Array<Int> = [];
    public function updateTexts(elapsed:Float = 0)
    {
        lerpSelected = FlxMath.lerp(selectionRow(), lerpSelected, Math.exp(-elapsed * 24));
        if(hSliceView != null) {hSliceView.renderRows(lerpSelected); return;}
        for(i in _lastVisibles) {grpSongs.members[i].visible = grpSongs.members[i].active = false; iconArray[i].visible = iconArray[i].active = false;}
        _lastVisibles = [];
        var min = Std.int(Math.max(0, Math.floor(lerpSelected) - _drawDistance));
        var max = Std.int(Math.min(visibleSongs.length, Math.ceil(lerpSelected) + _drawDistance));
        for(row in min...max)
        {
            var i = visibleSongs[row]; var item = grpSongs.members[i];
            var centerY = classicRowCenter + (row - lerpSelected) * classicRowSpacing;
            item.visible = true;
            item.setPosition(item.startPosition.x, centerY + item.startPosition.y);
            var icon = iconArray[i];
            icon.setPosition(classicIconX - icon.width / 2, centerY - icon.height / 2);
            icon.visible = true;
            _lastVisibles.push(i);
        }
    }

	override function destroy():Void
	{
		if(previewSound != null)
		{
			if(@:privateAccess FlxG.sound.music._sound == previewSound)
			{
				FlxG.sound.music.stop();
				if(!stopMusicPlay) FlxG.sound.playMusic(Paths.music('freakyMenu'));
			}
			releaseAutomaticPreview();
		}
		if(hSliceView != null) grpSongs.destroy();
		super.destroy();
		playerFilter=null;

		FlxG.autoPause = ClientPrefs.data.autoPause;
		if (!FlxG.sound.music.playing && !stopMusicPlay)
			FlxG.sound.playMusic(Paths.music('freakyMenu'));
	}	
}

class SongMetadata
{
	public var songName:String = "";
	public var displayName:String = "";
	public var week:Int = 0;
	public var songCharacter:String = "";
	public var color:Int = -7179779;
	public var folder:String = "";
	public var lastDifficulty:String = null;
	public var randomSelection:Bool = false;

	public function new(song:String, week:Int, songCharacter:String, color:Int)
	{
		this.songName = song;
		this.week = week;
		this.songCharacter = songCharacter;
		this.color = color;
		this.folder = Mods.currentModDirectory;
		if(this.folder == null) this.folder = '';
		this.displayName = backend.VSliceMods.displayName(song, this.folder);
	}
}
