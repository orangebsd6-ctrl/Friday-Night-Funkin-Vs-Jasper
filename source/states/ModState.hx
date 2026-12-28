package states;

import backend.ModStates;

/** Open a complete scripted screen with new ModState("custom/MyScreen", params). */
class ModState extends MusicBeatState
{
	public var scriptName:String;
	public var params:Dynamic;
	var missing:Bool;
	public function new(name:String, ?params:Dynamic)
	{
		super(); this.scriptName = name; this.params = params;
	}
	override function create():Void
	{
		super.create();
		missing = ModStates.find(Mods.currentModDirectory, scriptName) == null;
		if(missing)
		{
			var text = new FlxText(30, 30, FlxG.width - 60, 'Could not find mod state: ' + scriptName + '\nAdd states/' + scriptName + '.hx to the selected mod.\nPress Escape to return.', 22);
			text.setFormat(Paths.font('hslice-vcr.ttf'), 22, FlxColor.WHITE); add(text);
		}
	}
	override function update(elapsed:Float):Void
	{
		if(missing && FlxG.keys.justPressed.ESCAPE) {MusicBeatState.switchState(new MainMenuState()); return;}
		super.update(elapsed);
	}
}
