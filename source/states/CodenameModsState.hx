package states;

import backend.ModStates;

class CodenameModsState extends MusicBeatState
{
	var mods:Array<String> = [];
	var selected:Int = 0;
	var previousMod:String;
	var heading:FlxText;
	var list:FlxText;
	var detail:FlxText;
	public static var lastError:String = '';

	override function create():Void
	{
		previousMod = Mods.currentModDirectory;
		#if MODS_ALLOWED
		for(mod in Mods.getModDirectories())
			if(FileSystem.exists(Paths.mods(mod + '/data/config/modpack.ini')) || ModStates.hasStates(mod)) mods.push(mod);
		mods.sort(Reflect.compare);
		#end
		mods.insert(0, 'Jasper default');
		if(Mods.activeCodenameMod != '' && mods.indexOf(Mods.activeCodenameMod) >= 0) selected = mods.indexOf(Mods.activeCodenameMod);
		var bg = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xFF151727); add(bg);
		heading = new FlxText(50, 30, FlxG.width - 100, '', 30); heading.setFormat(Paths.font('vcr.ttf'), 30, FlxColor.WHITE, CENTER); add(heading);
		list = new FlxText(100, 110, FlxG.width - 200, '', 22); list.setFormat(Paths.font('vcr.ttf'), 22, FlxColor.WHITE); add(list);
		detail = new FlxText(45, FlxG.height - 105, FlxG.width - 90, '', 16); detail.setFormat(Paths.font('vcr.ttf'), 16, 0xFFFFD28B, CENTER); add(detail);
		refresh(); super.create();
	}
	function refresh():Void
	{
		var items = mods;
		heading.text = 'JASPER / CODENAME MODS';
		var first = Std.int(selected / 12) * 12;
		list.text = [for(i in first...Std.int(Math.min(items.length, first + 12))) (i == selected ? '> ' : '  ') + items[i] + (i > 0 && items[i] == Mods.activeCodenameMod ? '  [ACTIVE]' : '')].join('\n');
		detail.text = (lastError == '' ? 'UP / DOWN: choose     ENTER: switch mod     ESC: back\nJasper states/ and Codename data/states/ scripts load for the selected mod.' : lastError);
		lastError = '';
	}
	override function update(elapsed:Float):Void
	{
		super.update(elapsed);
		var items = mods;
		if(items.length > 0 && (controls.UI_UP_P || controls.UI_DOWN_P)) {selected = FlxMath.wrap(selected + (controls.UI_UP_P ? -1 : 1), 0, items.length - 1); refresh();}
		else if(controls.ACCEPT && items.length > 0)
		{
			Mods.activeCodenameMod = selected == 0 ? '' : mods[selected];
			Mods.loadTopMod();
			MusicBeatState.switchState(new MainMenuState());
		}
		else if(controls.BACK)
		{
			Mods.currentModDirectory = previousMod; MusicBeatState.switchState(new MainMenuState());
		}
	}
}
