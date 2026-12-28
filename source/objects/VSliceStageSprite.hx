package objects;

#if flxanimate
class VSliceStageSprite extends psychlua.ModchartAnimateSprite
{
	public var currentAnimation:String;
	var stageMatrix:flixel.math.FlxMatrix;

	public function new(data:Dynamic)
	{
		super(data.x, data.y);
		Paths.loadAnimateAtlas(this, data.image);
		origin = FlxPoint.get();
		if(data.atlasSettings != null && data.atlasSettings.applyStageMatrix == true)
		{
			stageMatrix = new flixel.math.FlxMatrix();
			stageMatrix.copyFrom(anim.stageInstance.matrix);
		}
		for(animation in (cast data.animations:Array<Dynamic>))
		{
			var indices:Array<Int> = cast animation.indices;
			if(animation.animType == 'symbol')
			{
				if(indices.length > 0) addAnimationBySymbolIndices(animation.anim, animation.name, indices, animation.fps, animation.loop);
				else anim.addBySymbol(animation.anim, animation.name, animation.fps, animation.loop);
			}
			else
			{
				var label = anim.getFrameLabel(animation.name);
				if(label == null) {trace('Missing stage frame label: ' + animation.name); continue;}
				var frames = label.getFrameIndices();
				if(indices.length > 0) frames = [for(index in indices) if(index >= 0 && index < frames.length) frames[index]];
				addAnimationBySymbolIndices(animation.anim, anim.stageInstance.symbol.name, frames, animation.fps, animation.loop);
			}
			addOffset(animation.anim, animation.offsets[0], animation.offsets[1]);
		}
		currentAnimation = data.firstAnimation;
		if(currentAnimation == null && data.animations.length > 0) currentAnimation = data.animations[0].anim;
		if(currentAnimation != null) playAnim(currentAnimation, true);
	}

	override public function playAnim(name:String, forced:Bool = false, ?reverse:Bool = false, ?startFrame:Int = 0)
	{
		if(!animOffsets.exists(name)) return;
		currentAnimation = name;
		super.playAnim(name, forced, reverse, startFrame);
		if(stageMatrix != null) anim.curInstance.matrix.copyFrom(stageMatrix);
	}

	public function dance(beat:Int):Void
	{
		var name = animOffsets.exists('danceLeft') && animOffsets.exists('danceRight') ?
			(beat % 2 == 0 ? 'danceLeft' : 'danceRight') : currentAnimation;
		if(name != null) playAnim(name, true);
	}
}
#end
