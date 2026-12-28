package backend;

import flixel.FlxG;
import flixel.system.scaleModes.BaseScaleMode;
import flixel.system.scaleModes.RatioScaleMode;

class FreeWindowScaleMode extends BaseScaleMode
{
	public static function viewSize(width:Int, height:Int, baseWidth:Int, baseHeight:Int):{width:Int, height:Int}
	{
		width = Std.int(Math.max(1, width)); height = Std.int(Math.max(1, height));
		var scale = Math.min(width / baseWidth, height / baseHeight);
		return {width: Std.int(Math.ceil(width / scale)), height: Std.int(Math.ceil(height / scale))};
	}

	override public function onMeasure(width:Int, height:Int):Void
	{
		if(width <= 0 || height <= 0) return;
		var oldWidth = FlxG.width; var oldHeight = FlxG.height;
		var size = viewSize(width, height, FlxG.initialWidth, FlxG.initialHeight);
		@:privateAccess FlxG.width = size.width;
		@:privateAccess FlxG.height = size.height;
		gameSize.set(width, height);
		deviceSize.set(width, height);
		updateScaleOffset();
		updateGamePosition();
		resizeFullCameras(oldWidth, oldHeight, size.width, size.height);
	}

	public static function resizeFullCameras(oldWidth:Int, oldHeight:Int, width:Int, height:Int):Void
	{
		if(FlxG.cameras == null || FlxG.cameras.list == null) return;
		for(camera in FlxG.cameras.list)
		{
			if(camera == null || camera.x != 0 || camera.y != 0 || camera.width != oldWidth || camera.height != oldHeight) continue;
			camera.setSize(width, height);
			if(camera == FlxG.camera)
			{
				camera.scroll.x += (oldWidth - width) / 2;
				camera.scroll.y += (oldHeight - height) / 2;
			}
		}
	}
}

class FreeWindowOffScaleMode extends RatioScaleMode
{
	override public function onMeasure(width:Int, height:Int):Void
	{
		if(width <= 0 || height <= 0) return;
		var oldWidth = FlxG.width; var oldHeight = FlxG.height;
		super.onMeasure(width, height);
		FreeWindowScaleMode.resizeFullCameras(oldWidth, oldHeight, FlxG.width, FlxG.height);
	}
}
