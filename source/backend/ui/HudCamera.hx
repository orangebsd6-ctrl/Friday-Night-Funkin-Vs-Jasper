package backend.ui;

import openfl.geom.Rectangle;

/** Keep 1280x720 HUD coordinates, but let effects extend into the free view. */
@:access(flixel.FlxCamera)
class HudCamera extends FlxCamera
{
	var viewportMask:Rectangle;
	public function new()
	{
		super(0, 0, FlxG.initialWidth, FlxG.initialHeight);
		refreshViewport(true);
	}
	public function refreshViewport(recenter:Bool = false):Void
	{
		if(_scrollRect == null || FlxG.scaleMode == null || width <= 0 || height <= 0) return;
		var padX = Math.max(0, (FlxG.width - width) / 2);
		var padY = Math.max(0, (FlxG.height - height) / 2);
		if(recenter) setPosition(padX, padY);
		if(FlxG.renderBlit) return;
		var sx = FlxG.scaleMode.scale.x * initialZoom;
		var sy = FlxG.scaleMode.scale.y * initialZoom;
		// scrollRect moves its contents when its origin changes; compensate for it.
		if(viewportMask == null) viewportMask = new Rectangle();
		viewportMask.setTo(-padX * sx, -padY * sy, (width + padX * 2) * sx, (height + padY * 2) * sy);
		_scrollRect.scrollRect = viewportMask;
		_scrollRect.x = -(width / 2 + padX) * sx;
		_scrollRect.y = -(height / 2 + padY) * sy;
		// Flixel's sprite culling must include the newly visible margins as well.
		viewMarginX = width * 0.5 * (scaleX - initialZoom) / scaleX - padX * initialZoom / scaleX;
		viewMarginY = height * 0.5 * (scaleY - initialZoom) / scaleY - padY * initialZoom / scaleY;
	}
	override public function onResize():Void {super.onResize(); refreshViewport(true);}
	override public function setScale(x:Float, y:Float):Void {super.setScale(x, y); refreshViewport();}
}
