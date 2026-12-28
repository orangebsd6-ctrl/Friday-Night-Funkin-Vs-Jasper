package backend.vslice;

import flixel.math.FlxMatrix;
import flxanimate.PsychFlxAnimate;
import openfl.geom.Rectangle;

/** Song-timed atlas inserts used by QT Rewired's collab character scripts. */
class CharacterParts
{
	var atlas:PsychFlxAnimate;
	var bounds:Rectangle;
	var transform:FlxMatrix = new FlxMatrix();
	var poses:Map<String, Array<Float>>;
	var localScale:Float;
	var lastFrame:Int = -1;
	var lastAnimation:String;

	public static function create(character:String, parents:Array<PsychFlxAnimate>):CharacterParts
	{
		var key:String;
		var placeholder:String;
		var scale:Float = 1;
		var poses:Map<String, Array<Float>>;
		switch(character)
		{
			case 'collab/cg5/cg5-collab':
				key = 'shared:characters/go-go-go/lipsync-cg5';
				placeholder = 'mouth lipsync placeholder';
				scale = 1.06;
				poses = [
				"singLEFT-lipsync" => [-37, -42.5, 0.2],
				"singDOWN-lipsync" => [-36, -43.5, 0.8],
				"singUP-lipsync" => [-32, -48, 0.1],
				"singRIGHT-lipsync" => [-31, -49, -0.2]
				];
			case 'collab/cg5/ironmouse-collab':
				key = 'shared:characters/go-go-go/lipsync-ironmouse';
				placeholder = 'mouth placeholder';
				poses = [
				"singLEFT" => [-43.5, -75, -0.2],
				"singDOWN" => [-45, -74.5, 0.3],
				"singUP" => [-42, -76.5, -0.8],
				"singRIGHT" => [-42, -77, 0.2],
				"singLEFTmiss" => [-43.5, -74.5, -0.2],
				"singDOWNmiss" => [-45, -73, 0.3],
				"singUPmiss" => [-42, -76, -0.8],
				"singRIGHTmiss" => [-42, -76.5, 0.2],
				"singLEFT-beautiful" => [-43.5, -74.5, -0.2],
				"singDOWN-beautiful" => [-45, -73, 0.3],
				"singUP-beautiful" => [-42, -76, -0.8],
				"singRIGHT-beautiful" => [-42, -76.5, 0.2],
				"singLEFTmiss-beautiful" => [-43.5, -74.5, -0.2],
				"singDOWNmiss-beautiful" => [-45, -73, 0.3],
				"singUPmiss-beautiful" => [-42, -76, -0.8],
				"singRIGHTmiss-beautiful" => [-42, -76.5, 0.2],
				"singLEFT-cool" => [-43.25, -75, -0.8],
				"singDOWN-cool" => [-46.75, -71, -0.6],
				"singUP-cool" => [-44, -74.75, 0.2],
				"singRIGHT-cool" => [-43.75, -75, -0.4],
				"singDOWN-go" => [-46.75, -71, -0.6],
				"singLEFTmiss-cool" => [-43.25, -75, -0.8],
				"singDOWNmiss-cool" => [-46.75, -71, -0.6],
				"singUPmiss-cool" => [-44, -74.75, 0.2],
				"singRIGHTmiss-cool" => [-43.75, -75, -0.4],
				"mistakeAnimation" => [-40.75, -78, -0.6],
				"stayAnimation" => [-47, -72, 1.2]
				];
			default: return null;
		}
		if(!Paths.fileExists('images/' + key + '/Animation.json', TEXT)) return null;
		var targets:Array<{parent:PsychFlxAnimate, symbol:String}> = [];
		for(parent in parents) for(symbol in parent.anim.symbolDictionary.keys())
			if(symbol.toLowerCase() == placeholder || symbol.toLowerCase().endsWith('/' + placeholder))
				targets.push({parent: parent, symbol: symbol});
		if(targets.length == 0) return null;
		var result = new CharacterParts(key, scale, poses);
		for(target in targets) target.parent.insertSymbol(target.symbol, result.atlas, result.transform);
		return result;
	}

	function new(key:String, scale:Float, poses:Map<String, Array<Float>>)
	{
		localScale = scale;
		this.poses = poses;
		atlas = new PsychFlxAnimate();
		atlas.showPivot = false;
		Paths.loadAnimateAtlas(atlas, key);
		@:privateAccess atlas.origin = FlxPoint.get();
		atlas.anim.metadata.skipFilters = true;
		atlas.anim.playElement(null, true);
		atlas.anim.pause();
		bounds = atlas.measureTimelineBounds();
		synchronize('', 0);
	}

	public function synchronize(animation:String, songTime:Float):Void
	{
		if(animation != lastAnimation)
		{
			lastAnimation = animation;
			var pose = poses.get(animation);
			if(pose == null && animation != null) pose = poses.get(animation.replace('miss', ''));
			var offsetX = pose == null ? 0 : pose[0];
			var offsetY = pose == null ? 0 : pose[1];
			var angle = pose == null ? 0 : pose[2];
			var originX = bounds.width / 2 + offsetX;
			var originY = bounds.height / 2 + offsetY;
			transform.identity();
			transform.translate(-bounds.x - originX, -bounds.y - originY);
			transform.scale(localScale, localScale);
			if(angle != 0) transform.rotate(angle * Math.PI / 180);
			transform.translate(originX - offsetX, originY - offsetY);
		}
		var frame = Std.int(Math.min(atlas.anim.length - 1, Math.max(0, Math.isFinite(songTime) ? songTime : 0) * 24 / 1000));
		if(frame != lastFrame)
		{
			lastFrame = frame;
			atlas.anim.curFrame = frame;
			atlas.anim.update(0);
		}
	}

	public function graphics():Array<flixel.graphics.FlxGraphic>
	{
		var result:Array<flixel.graphics.FlxGraphic> = [];
		if(atlas != null && atlas.frames != null) for(frame in atlas.frames.frames)
			if(frame.parent != null && !result.contains(frame.parent)) result.push(frame.parent);
		return result;
	}

	public function destroy():Void
	{
		if(atlas != null) atlas.destroy();
		atlas = null; bounds = null; transform = null; poses = null;
	}
}
