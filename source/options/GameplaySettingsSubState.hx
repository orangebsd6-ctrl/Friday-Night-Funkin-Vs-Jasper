package options;

@:access(options.BaseOptionsMenu)
class GameplaySettingsSubState extends BaseOptionsMenu
{
	var iconBopPreview:FlxSpriteGroup;
	var previewPlayer:objects.HealthIcon;
	var previewOpponent:objects.HealthIcon;
	var previewClock:Float = 0;
	var previewBeat:Int = 0;
	var previewWasVisible:Bool = false;
	var freakyMenuOption:Option;
	var freakyMenuValue:FlxText;
	var displayedFolder:String;

	public function new()
	{
		title = Language.getPhrase('gameplay_menu', 'Gameplay Settings');
		rpcTitle = 'Gameplay Settings Menu'; //for Discord Rich Presence

		//I'd suggest using "Downscroll" as an example for making your own option since it is the simplest here
		var option:Option = new Option('Downscroll', //Name
			'If checked, notes go Down instead of Up, simple enough.', //Description		devmode
			'downScroll', //Save data variable name
			BOOL); //Variable type
		addOption(option);

		var option:Option = new Option('HUD Style',
			'Choose how the gameplay HUD is arranged.',
			'hudStyle',
			STRING,
			['Jasper', 'V-Slice', 'Psych', 'Kade', 'Codename', 'H-Slice+JS', 'JS Engine', 'Forever', 'FPS Plus']);
		addOption(option);

		var option:Option = new Option('Arrow Layout',
			'Choose receptor placement, lane spacing and note size from an engine.',
			'arrowLayout', STRING, backend.ArrowLayout.styles.copy());
		addOption(option);

		var option:Option = new Option('Note Hit Style',
			'Choose an engine timing and receptor-feedback preset.\nMatch HUD follows HUD Style. Psych / H-Slice / JS keep your timing settings.',
			'noteHitStyle', STRING, backend.NoteHitStyle.styles.copy());
		addOption(option);

		var option:Option = new Option('Icon Bop Style',
			'Choose how both health icons dance to the beat.\nMatch HUD follows your HUD Style; Off disables the bop.',
			'iconBopStyle',
			STRING,
			IconBop.styles.copy());
		addOption(option);
		option.onChange = restartIconPreview;

		var option:Option = new Option('Icon Bop Strength',
			'Adjust the size and movement of the icon bop.\n100% uses the original style. 0% disables movement.',
			'iconBopStrength',
			PERCENT);
		option.minValue = 0;
		option.maxValue = 2;
		option.changeValue = 0.1;
		option.scrollSpeed = 1;
		option.decimals = 0;
		addOption(option);
		option.onChange = restartIconPreview;

		var option:Option = new Option('New Freeplay',
			'Use H-Slice\'s Freeplay with animated capsules, albums and DJs.',
			'newFreeplay',
			BOOL);
		addOption(option);

		addOption(new Option('Mod Categorising',
			'Give each mod its own Freeplay list.\nPress Q / E beside the difficulty to switch mods.',
			'modCategorising', BOOL));

		var menuFolders:Array<String> = ['Default'];
		#if MODS_ALLOWED
		var availableMods = Mods.getModDirectories();
		availableMods.sort(Reflect.compare);
		for(folder in availableMods) if(!menuFolders.contains(folder)) menuFolders.push(folder);
		if(ClientPrefs.data.freakyMenuMod != null && !menuFolders.contains(ClientPrefs.data.freakyMenuMod))
			menuFolders.push(ClientPrefs.data.freakyMenuMod);
		#end
		var option:Option = new Option('FreakyMenu:',
			'Use left and right to choose a mod folder for music/freakyMenu.ogg.\nMissing files use the normal menu music.',
			'freakyMenuMod', STRING, menuFolders);
		freakyMenuOption = option;
		addOption(option);
		option.onChange = function() {
			if(!OptionsState.onPlayState) FlxG.sound.playMusic(Paths.music('freakyMenu'), 0.7);
		};

		var option:Option = new Option('Character Select',
			'Choose your playable character before entering Freeplay.\nPress your Player Selection key in Freeplay to change it.',
			'characterSelect', BOOL);
		addOption(option);

		var option:Option = new Option('Middlescroll',
			'If checked, your notes get centered.',
			'middleScroll',
			BOOL);
		addOption(option);

		var option:Option = new Option('Opponent Notes',
			'If unchecked, opponent notes get hidden.',
			'opponentStrums',
			BOOL);
		addOption(option);

		var option:Option = new Option('Animated Opponent Arrows',
			'Animate opponent receptors when their notes are hit.',
			'animatedOpponentArrows', BOOL);
		addOption(option);

		var option:Option = new Option('Overheal',
			'Allow health up to 200%. After healing, hold excess health for 2 seconds,\nthen drain 15 percentage points per second back to 100%.',
			'overheal', BOOL);
		addOption(option);

		var option:Option = new Option('Ghost Tapping',
			"If checked, you won't get misses from pressing keys\nwhile there are no notes able to be hit.",
			'ghostTapping',
			BOOL);
		addOption(option);
		
		var option:Option = new Option('Auto Pause',
			"If checked, the game automatically pauses if the screen isn't on focus.",
			'autoPause',
			BOOL);
		addOption(option);
		option.onChange = onChangeAutoPause;

		var option:Option = new Option('Disable Reset Button',
			"If checked, pressing Reset won't do anything.",
			'noReset',
			BOOL);
		addOption(option);

		var option:Option = new Option('Sustains as One Note',
			"If checked, Hold Notes can't be pressed if you miss,\nand count as a single Hit/Miss.\nUncheck this if you prefer the old Input System.",
			'guitarHeroSustains',
			BOOL);
		addOption(option);

		var option:Option = new Option('Hitsound Volume',
			'Funny notes does "Tick!" when you hit them.',
			'hitsoundVolume',
			PERCENT);
		addOption(option);
		option.scrollSpeed = 1.6;
		option.minValue = 0.0;
		option.maxValue = 1;
		option.changeValue = 0.1;
		option.decimals = 1;
		option.onChange = onChangeHitsoundVolume;

		var option:Option = new Option('Rating Offset',
			'Changes how late/early you have to hit for a "Sick!"\nHigher values mean you have to hit later.',
			'ratingOffset',
			INT);
		option.displayFormat = '%vms';
		option.scrollSpeed = 20;
		option.minValue = -30;
		option.maxValue = 30;
		addOption(option);

		var option:Option = new Option('Sick! Hit Window',
			'Changes the amount of time you have\nfor hitting a "Sick!" in milliseconds.',
			'sickWindow',
			FLOAT);
		option.displayFormat = '%vms';
		option.scrollSpeed = 15;
		option.minValue = 15.0;
		option.maxValue = 45.0;
		option.changeValue = 0.1;
		addOption(option);

		var option:Option = new Option('Good Hit Window',
			'Changes the amount of time you have\nfor hitting a "Good" in milliseconds.',
			'goodWindow',
			FLOAT);
		option.displayFormat = '%vms';
		option.scrollSpeed = 30;
		option.minValue = 15.0;
		option.maxValue = 90.0;
		option.changeValue = 0.1;
		addOption(option);

		var option:Option = new Option('Bad Hit Window',
			'Changes the amount of time you have\nfor hitting a "Bad" in milliseconds.',
			'badWindow',
			FLOAT);
		option.displayFormat = '%vms';
		option.scrollSpeed = 60;
		option.minValue = 15.0;
		option.maxValue = 135.0;
		option.changeValue = 0.1;
		addOption(option);

		var option:Option = new Option('Safe Frames',
			'Changes how many frames you have for\nhitting a note earlier or late.',
			'safeFrames',
			FLOAT);
		option.scrollSpeed = 5;
		option.minValue = 2;
		option.maxValue = 10;
		option.changeValue = 0.1;
		addOption(option);

		var option:Option = new Option('Developer Mode', //Name
			'Enables stuff like the debug buttons and editors.', //Description
			'devmode', //Save data variable name
			BOOL); //Variable type
		addOption(option);

		super();
		freakyMenuValue = new FlxText(0, 0, 650, '', 24);
		freakyMenuValue.setFormat(Paths.font('vcr.ttf'), 24, FlxColor.WHITE);
		freakyMenuValue.textField.wordWrap = false;
		add(freakyMenuValue);

		iconBopPreview = new FlxSpriteGroup(FlxG.width - 224, 12);
		var panel = new FlxSprite().makeGraphic(210, 124, 0xCC171226);
		iconBopPreview.add(panel);
		var caption = new FlxText(0, 6, 210, 'PREVIEW - 120 BPM', 16);
		caption.setFormat(Paths.font('vcr.ttf'), 16, FlxColor.WHITE, CENTER);
		iconBopPreview.add(caption);
		previewOpponent = new objects.HealthIcon('dad');
		previewOpponent.setPosition(22, 40);
		iconBopPreview.add(previewOpponent);
		previewPlayer = new objects.HealthIcon('bf', true);
		previewPlayer.setPosition(116, 40);
		iconBopPreview.add(previewPlayer);
		iconBopPreview.visible = false;
		add(iconBopPreview);
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		var folderLabel = freakyMenuOption.child;
		if(folderLabel != null)
		{
			freakyMenuValue.visible = folderLabel.visible;
			freakyMenuValue.alpha = folderLabel.alpha;
			freakyMenuValue.setPosition(folderLabel.x, folderLabel.y + 12);
			var value = Std.string(freakyMenuOption.getValue());
			if(value != displayedFolder)
			{
				displayedFolder = value;
				freakyMenuValue.size = 24;
				freakyMenuValue.text = value;
				var available = Math.max(150, FlxG.width - folderLabel.x - 24);
				if(freakyMenuValue.textField.textWidth > available)
					freakyMenuValue.size = Std.int(Math.max(10, 24 * available / freakyMenuValue.textField.textWidth));
			}
			folderLabel.visible = false;
		}
		var visible = curOption != null && (curOption.variable == 'iconBopStyle' || curOption.variable == 'iconBopStrength');
		iconBopPreview.visible = visible;
		iconBopPreview.x = FlxG.width - 224;
		if(visible)
		{
			if(!previewWasVisible) restartIconPreview();
			previewClock += elapsed;
			if(previewClock >= 0.5)
			{
				previewBeat += Std.int(previewClock / 0.5);
				previewClock %= 0.5;
				bopPreview();
			}
			var style = IconBop.resolve(ClientPrefs.data.iconBopStyle, ClientPrefs.data.hudStyle);
			previewPlayer.updateBop(elapsed, style, ClientPrefs.data.iconBopStrength, 0.5);
			previewOpponent.updateBop(elapsed, style, ClientPrefs.data.iconBopStrength, 0.5);
		}
		previewWasVisible = visible;
	}

	function restartIconPreview():Void
	{
		previewClock = 0;
		if(previewPlayer != null) bopPreview();
	}

	function bopPreview():Void
	{
		var style = IconBop.resolve(ClientPrefs.data.iconBopStyle, ClientPrefs.data.hudStyle);
		previewPlayer.bop(previewBeat, 0.5, style, ClientPrefs.data.iconBopStrength, 1, 0.5);
		previewOpponent.bop(previewBeat, 0.5, style, ClientPrefs.data.iconBopStrength, 1, 0.5);
	}

	function onChangeHitsoundVolume()
		FlxG.sound.play(Paths.sound('hitsound'), ClientPrefs.data.hitsoundVolume);

	function onChangeAutoPause()
		FlxG.autoPause = ClientPrefs.data.autoPause;
}
