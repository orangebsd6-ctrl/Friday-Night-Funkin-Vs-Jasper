package backend;

typedef WindowSize = {width:Int, height:Int};

class WindowResolution
{
	public static function parse(width:String, height:String):Null<WindowSize>
	{
		if(width == null || height == null) return null;
		width = width.trim(); height = height.trim();
		if(!~/^[0-9]{1,4}$/.match(width) || !~/^[0-9]{1,4}$/.match(height)) return null;
		var w = Std.parseInt(width); var h = Std.parseInt(height);
		if(w < 320 || h < 180 || w > 7680 || h > 4320) return null;
		return {width: w, height: h};
	}

	public static function fit(size:WindowSize, availableWidth:Int, availableHeight:Int):WindowSize
	{
		var scale = Math.min(1, Math.min(Math.max(320, availableWidth) / size.width, Math.max(180, availableHeight) / size.height));
		return {width: Std.int(Math.max(320, Math.floor(size.width * scale))), height: Std.int(Math.max(180, Math.floor(size.height * scale)))};
	}

	public static function apply(size:WindowSize):WindowSize
	{
		#if desktop
		var window = FlxG.stage.window;
		FlxG.fullscreen = false;
		window.maximized = false;
		var bounds = window.display.bounds;
		var fitted = fit(size, Std.int(bounds.width), Std.int(bounds.height) - 64);
		window.resize(fitted.width, fitted.height);
		window.move(Std.int(bounds.x + (bounds.width - window.width) / 2), Std.int(bounds.y + (bounds.height - window.height) / 2));
		ClientPrefs.applyFreeWindow();
		return {width: window.width, height: window.height};
		#else
		return size;
		#end
	}

	public static function restore():Void
	{
		if(!ClientPrefs.data.customResolution) return;
		var size = parse(Std.string(ClientPrefs.data.windowWidth), Std.string(ClientPrefs.data.windowHeight));
		if(size != null) apply(size);
	}
}
