package options;

import states.MainMenuState;
import backend.StageData;

class OptionsState extends MusicBeatState
{
	var options:Array<String> = [
		'Main Game',
		#if MODS_ALLOWED 'Mod Settings', #end
		'Note Colors',
		'Controls',
		'Multi-Key Controls',
		'Adjust Delay and Combo',
		'Graphics',
		'Optimization',
		#if desktop 'Resolution', #end
		'Visuals',
		'Gameplay'
		#if TRANSLATIONS_ALLOWED , 'Language' #end
	];
	private var grpOptions:FlxTypedGroup<Alphabet>;
	private static var curSelected:Int = 0;
	#if (android || ios)
	@:native("categoryPageSize")
	#end
	static inline var PAGE_SIZE:Int = 5;
	var pageText:FlxText;
	public static var menuBG:FlxSprite;
	public static var onPlayState:Bool = false;

	function openSelectedSubstate(label:String) {
		switch(label)
		{
			case 'Main Game':
				openSubState(new options.MainGameSettingsSubState());
			#if MODS_ALLOWED
			case 'Mod Settings':
				openSubState(new options.ModSettingsMenu());
			#end
			case 'Note Colors':
				openSubState(new options.NotesColorSubState());
			case 'Multi-Key Controls':
				openSubState(new options.MultiKeyControlsSubState());
			case 'Controls':
				openSubState(new options.ControlsSubState());
			case 'Optimization':
				openSubState(new options.OptimizationSettingsSubState());
			case 'Graphics':
				openSubState(new options.GraphicsSettingsSubState());
			#if desktop
			case 'Resolution':
				openSubState(new options.ResolutionSubState());
			#end
			case 'Visuals':
				openSubState(new options.VisualsSettingsSubState());
			case 'Gameplay':
				openSubState(new options.GameplaySettingsSubState());
			case 'Adjust Delay and Combo':
				MusicBeatState.switchState(new options.NoteOffsetState());
			case 'Language':
				openSubState(new options.LanguageSubState());
		}
	}

	var selectorLeft:Alphabet;
	var selectorRight:Alphabet;

	override function create()
	{
		#if DISCORD_ALLOWED
		DiscordClient.changePresence("Options Menu", null);
		#end

		var bg:FlxSprite = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.antialiasing = ClientPrefs.data.antialiasing;
		bg.color = 0xFFea71fd;
		bg.updateHitbox();

		bg.screenCenter();
		add(bg);

		grpOptions = new FlxTypedGroup<Alphabet>();
		add(grpOptions);

		for (num => option in options)
		{
			var optionText:Alphabet = new Alphabet(0, 0, Language.getPhrase('options_$option', option), true);
			optionText.setScale(0.7);
			if(optionText.width > FlxG.width - 180) optionText.setScale(0.7 * (FlxG.width - 180) / optionText.width);
			optionText.screenCenter(X);
			grpOptions.add(optionText);
		}

		selectorLeft = new Alphabet(0, 0, '>', true);
		add(selectorLeft);
		selectorRight = new Alphabet(0, 0, '<', true);
		add(selectorRight);
		pageText = new FlxText(0, FlxG.height - 35, FlxG.width, '', 16);
		pageText.setFormat(Paths.font('vcr.ttf'), 16, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		pageText.visible = options.length > PAGE_SIZE;
		add(pageText);

		changeSelection();
		ClientPrefs.saveSettings();

		super.create();
	}

	override function closeSubState()
	{
		super.closeSubState();
		ClientPrefs.saveSettings();
		#if DISCORD_ALLOWED
		DiscordClient.changePresence("Options Menu", null);
		#end
	}

	override function update(elapsed:Float) {
		super.update(elapsed);

		if (controls.UI_UP_P)
			changeSelection(-1);
		if (controls.UI_DOWN_P)
			changeSelection(1);
		if(options.length > PAGE_SIZE && FlxG.keys.justPressed.PAGEUP) changePage(-1);
		if(options.length > PAGE_SIZE && FlxG.keys.justPressed.PAGEDOWN) changePage(1);

		if (controls.BACK)
		{
			FlxG.sound.play(Paths.sound('cancelMenu'));
			if(onPlayState)
			{
				StageData.loadDirectory(PlayState.SONG);
				LoadingState.loadAndSwitchState(new PlayState());
				FlxG.sound.music.volume = 0;
			}
			else MusicBeatState.switchState(new MainMenuState());
		}
		else if (controls.ACCEPT) openSelectedSubstate(options[curSelected]);
	}
	
	function changeSelection(change:Int = 0)
	{
		curSelected = FlxMath.wrap(curSelected + change, 0, options.length - 1);

		var page = Std.int(curSelected / PAGE_SIZE);
		var first = page * PAGE_SIZE;
		var count = Std.int(Math.min(PAGE_SIZE, options.length - first));
		var spacing = Math.min(78, (FlxG.height - 120) / Math.max(1, count));
		for (num => item in grpOptions.members)
		{
			item.visible = num >= first && num < first + count;
			if(!item.visible) continue;
			item.y = (FlxG.height - count * spacing) / 2 + (num - first) * spacing;
			item.targetY = num - curSelected;
			item.alpha = 0.6;
			if (item.targetY == 0)
			{
				item.alpha = 1;
				selectorLeft.x = item.x - 63;
				selectorLeft.y = item.y;
				selectorRight.x = item.x + item.width + 15;
				selectorRight.y = item.y;
			}
		}
		pageText.text = 'PAGE ' + (page + 1) + ' / ' + Std.int(Math.ceil(options.length / PAGE_SIZE)) + '   PAGE UP / DOWN';
		FlxG.sound.play(Paths.sound('scrollMenu'));
	}
	function changePage(direction:Int):Void
	{
		var pages = Std.int(Math.ceil(options.length / PAGE_SIZE));
		var page = FlxMath.wrap(Std.int(curSelected / PAGE_SIZE) + direction, 0, pages - 1);
		curSelected = Std.int(Math.min(page * PAGE_SIZE + curSelected % PAGE_SIZE, options.length - 1));
		changeSelection();
	}

	override function destroy()
	{
		ClientPrefs.loadPrefs();
		super.destroy();
	}
}
