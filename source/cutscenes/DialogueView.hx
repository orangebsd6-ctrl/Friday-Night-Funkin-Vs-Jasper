package cutscenes;

import flixel.FlxBasic;

/** FlxSpriteGroup broadcasts visibility to its children. Preserve every flag. */
class DialogueView
{
	var saved:Array<{object:FlxBasic, visible:Bool}> = [];
	public function new(groups:Array<FlxBasic>)
	{
		for(group in groups) remember(group);
		for(group in groups) if(group != null) group.visible = false;
	}
	function remember(object:FlxBasic):Void
	{
		if(object == null) return;
		saved.push({object:object, visible:object.visible});
		if(Std.isOfType(object, FlxSpriteGroup))
			for(child in (cast object:FlxSpriteGroup).members) remember(child);
	}
	public function restore():Void
	{
		// Restore parents first, then their original child-specific flags.
		for(item in saved) item.object.visible = item.visible;
		saved = [];
	}
}
