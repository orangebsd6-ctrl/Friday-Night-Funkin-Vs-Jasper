package options;

import backend.MultiKey;
import backend.InputFormatter;
import flixel.input.keyboard.FlxKey;

class MultiKeyControlsSubState extends MusicBeatSubstate
{
	var count:Int = 6;
	var lane:Int = 0;
	var alternate:Int = 0;
	var listening:Bool = false;
	var ready:Float = 0.2;
	var heading:FlxText;
	var rows:Array<FlxText> = [];
	var help:FlxText;
	public function new()
	{
		super();
		MultiKey.registerDefaults();
		add(new FlxSprite().makeGraphic(FlxG.width,FlxG.height,0xF2151B30));
		heading = new FlxText(20,28,FlxG.width-40,'',28); heading.alignment=CENTER; add(heading);
		for(i in 0...12) {var row=new FlxText(FlxG.width*0.14,100+i*38,FlxG.width*0.72,'',21);rows.push(row);add(row);}
		help = new FlxText(20,FlxG.height-92,FlxG.width-40,'',17);help.alignment=CENTER;add(help);
		refresh();
	}
	function refresh():Void
	{
		heading.text='Multi-Key Controls  < ${count}K >';
		var first=Std.int(lane/12)*12;
		var names=MultiKey.actions(count);
		for(i=>row in rows)
		{
			var n=first+i;row.visible=n<count;
			if(!row.visible)continue;
			var binds=ClientPrefs.keyBinds.get(names[n]);
			var primary=binds.length>0?InputFormatter.getKeyName(binds[0]):'---';
			var secondary=binds.length>1?InputFormatter.getKeyName(binds[1]):'---';
			row.text='${n==lane?">":" "} Lane ${n+1}  ${["LEFT","DOWN","UP","RIGHT","CENTER"][MultiKey.direction(n,count)]}      '+
				(n==lane&&alternate==0?'['+primary+']':primary)+'     '+(n==lane&&alternate==1?'['+secondary+']':secondary);
			row.color=n==lane?0xFF65E4D1:FlxColor.WHITE;
		}
		help.text=listening?'Press a key. Escape cancels. Delete clears this binding.':
			'Q / E: key count   Up / Down: lane   Left / Right: primary / alternate\nEnter: rebind   R: reset this layout   Escape: save and return';
	}
	function bind(key:FlxKey):Void
	{
		var names=MultiKey.actions(count);var selected=ClientPrefs.keyBinds.get(names[lane]).copy();
		while(selected.length<2)selected.push(NONE);
		var previous=selected[alternate];
		// Move an occupied binding, keeping one keyboard key assigned to one lane.
		if(key!=NONE)for(i=>name in names)if(i!=lane)
		{
			var other=ClientPrefs.keyBinds.get(name).copy();
			for(slot in 0...other.length)if(other[slot]==key)other[slot]=previous;
			ClientPrefs.keyBinds.set(name,other);
		}
		selected[alternate]=key;ClientPrefs.keyBinds.set(names[lane],selected);listening=false;ready=0.15;refresh();
	}
	override function update(elapsed:Float):Void
	{
		super.update(elapsed);if(ready>0){ready-=elapsed;return;}
		if(listening)
		{
			if(FlxG.keys.justPressed.ESCAPE){listening=false;ready=.15;refresh();return;}
			var key:FlxKey=FlxG.keys.firstJustPressed();
			if(key!=NONE)bind(key==DELETE?NONE:key);
			return;
		}
		if(FlxG.keys.justPressed.ESCAPE || FlxG.keys.justPressed.BACKSPACE){ClientPrefs.saveSettings();close();return;}
		if(FlxG.keys.justPressed.Q || FlxG.keys.justPressed.E){count=FlxMath.wrap(count+(FlxG.keys.justPressed.Q?-1:1),1,24);lane=0;}
		if(FlxG.keys.justPressed.UP)lane=FlxMath.wrap(lane-1,0,count-1);
		if(FlxG.keys.justPressed.DOWN)lane=FlxMath.wrap(lane+1,0,count-1);
		if(FlxG.keys.justPressed.LEFT || FlxG.keys.justPressed.RIGHT)alternate=1-alternate;
		if(FlxG.keys.justPressed.R)for(name in MultiKey.actions(count))ClientPrefs.keyBinds.set(name,ClientPrefs.defaultKeys.get(name).copy());
		if(FlxG.keys.justPressed.ENTER){listening=true;ready=.15;}
		refresh();
	}
}
