package options;

/** Lists installed mods with settings without activating them or loading their assets. */
class ModSettingsMenu extends MusicBeatSubstate
{
	#if (android || ios)
	@:native("modPageSize")
	#end
	static inline var PAGE_SIZE = 5;
	var mods:Array<{folder:String, name:String, settings:Array<Dynamic>}> = [];
	var rows:Array<Alphabet> = [];
	var selected:Int = 0;
	var footer:FlxText;
	var acceptDelay:Float = 0.15;

	public function new()
	{
		super();
		#if MODS_ALLOWED
		for(folder in Mods.getModDirectories())
		{
			var path = backend.VSliceMods.resolve(folder,'data/settings.json');
			if(path == null || !FileSystem.exists(path)) continue;
			try
			{
				var data:Dynamic = tjson.TJSON.parse(File.getContent(path));
				if(!Std.isOfType(data, Array) || (cast data:Array<Dynamic>).length == 0) continue;
				var pack = Mods.getPack(folder);
				mods.push({folder:folder, name:pack != null && pack.name != null ? Std.string(pack.name) : folder, settings:cast data});
			}
			catch(e:Dynamic) trace('Cannot read mod settings for $folder: $e');
		}
		#end
		mods.sort(function(a, b) return Reflect.compare(a.name.toLowerCase(), b.name.toLowerCase()));
		add(new backend.ui.FunkinMenuBackdrop('Mod Settings',0xFFEA71FD));
		for(i in 0...PAGE_SIZE)
		{
			var row = new Alphabet(90,140+i*92,'',true);
			add(row);rows.push(row);
		}
		footer = new FlxText(30, FlxG.height - 49, FlxG.width - 60, '', 18);
		footer.setFormat(Paths.font('vcr.ttf'), 18, FlxColor.WHITE, CENTER);
		add(footer);
		refresh();
	}

	function refresh():Void
	{
		var page = Std.int(selected / PAGE_SIZE);
		for(i in 0...rows.length)
		{
			var index = page * PAGE_SIZE + i;
			rows[i].visible = index < mods.length;
			if(index >= mods.length) continue;
			rows[i].text = (index == selected ? '> ' : '') + mods[index].name;
			rows[i].setScale(0.65);if(rows[i].width>FlxG.width-180)rows[i].setScale(0.65*(FlxG.width-180)/rows[i].width);
			rows[i].x=index==selected?90:115;
			rows[i].alpha = index == selected ? 1 : 0.55;
		}
		if(mods.length == 0)
		{
			rows[0].visible = true;
			rows[0].text = 'No installed mods have settings.';
		}
		footer.text = (mods.length > 0 ? 'PAGE ' + (page + 1) + ' / ' + Math.ceil(mods.length / PAGE_SIZE) + '  |  ENTER: Edit\n' : '')
			+ 'UP / DOWN: Select   PAGE UP / DOWN: Page   ESC: Back';
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		acceptDelay -= elapsed;
		if(controls.BACK) { close(); return; }
		if(mods.length == 0) return;
		var change = controls.UI_UP_P ? -1 : controls.UI_DOWN_P ? 1 : 0;
		if(FlxG.keys.justPressed.PAGEUP) change = -PAGE_SIZE;
		if(FlxG.keys.justPressed.PAGEDOWN) change = PAGE_SIZE;
		if(change != 0) {backend.ui.FunkinMenuBackdrop.scroll(); selected = FlxMath.wrap(selected + change, 0, mods.length - 1); refresh(); }
		if(controls.ACCEPT && acceptDelay <= 0)
		{
			var mod = mods[selected];
			openSubState(new ModSettingsSubState(mod.settings, mod.folder, mod.name));
		}
	}

	override function closeSubState():Void
	{
		super.closeSubState();
		acceptDelay = 0.15;
	}
}
