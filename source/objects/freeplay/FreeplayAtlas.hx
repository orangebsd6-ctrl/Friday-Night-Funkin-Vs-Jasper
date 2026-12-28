package objects.freeplay;

#if flxanimate
/** H-Slice's exported timelines, retaining their original stage transforms. */
class FreeplayAtlas extends flxanimate.PsychFlxAnimate
{
	var savedFrame:flixel.graphics.frames.FlxFrame;
	public function new(x:Float, y:Float, key:String)
	{
		super(x, y);
		Paths.loadAnimateAtlas(this, 'freeplay/hslice/' + key);
		antialiasing = ClientPrefs.data.antialiasing;
	}

	public function label(name:String, loop:Bool = false):Void
	{
		var frameLabel = anim.getFrameLabel(name);
		if(frameLabel == null) return;
		if(anim.getByName(name) == null)
			addAnimationBySymbolIndices(name, anim.stageInstance.symbol.name, frameLabel.getFrameIndices(), 24, loop);
		anim.play(name, true);
		anim.curInstance.matrix.copyFrom(anim.stageInstance.matrix);
	}

	public function albumGraphic(graphic:flixel.graphics.FlxGraphic):Void
	{
		var destination = frames.getByIndex(0);
		if(savedFrame == null) savedFrame = destination.copyTo();
		graphic.imageFrame.frame.copyTo(destination);
		@:privateAccess {
			destination.tileMatrix[0] = savedFrame.frame.width / destination.frame.width;
			destination.tileMatrix[3] = savedFrame.frame.height / destination.frame.height;
		}
	}

	override function destroy():Void
	{
		if(savedFrame != null) {savedFrame.copyTo(frames.getByIndex(0)); savedFrame.destroy(); savedFrame = null;}
		super.destroy();
	}
}
#end
