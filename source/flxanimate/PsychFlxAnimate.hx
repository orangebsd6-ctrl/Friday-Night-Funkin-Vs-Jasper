package flxanimate;

import flixel.util.FlxDestroyUtil;
import flixel.system.FlxAssets.FlxGraphicAsset;
import flxanimate.frames.FlxAnimateFrames;
import flxanimate.data.AnimationData;
import flxanimate.FlxAnimate as OriginalFlxAnimate;

private typedef AtlasSymbolInsert = {
	atlas:PsychFlxAnimate,
	local:flixel.math.FlxMatrix,
	parent:flixel.math.FlxMatrix,
	draw:flixel.math.FlxMatrix,
	color:openfl.geom.ColorTransform
}

class PsychFlxAnimate extends OriginalFlxAnimate
{
	var measuringBounds:openfl.geom.Rectangle;
	var hasMeasuredLimb:Bool;
	var indexedAnimationId:Int = 0;
	var symbolInserts:Map<String, AtlasSymbolInsert>;

	public function addAnimationBySymbolIndices(name:String, symbol:String, indices:Array<Int>, fps:Float = 0, loop:Bool = true):Void
	{
		if(anim.symbolDictionary == null || !anim.symbolDictionary.exists(symbol)) return;
		// FlxAnim stores generated timelines in the atlas dictionary. A public name
		// such as "idle" can already be a limb in that atlas, creating a cycle.
		var timeline:String;
		do {timeline = '__jasper_indexed_${indexedAnimationId++}';}
		while(anim.symbolDictionary.exists(timeline) || anim.getByName(timeline) != null);
		anim.addBySymbolIndices(timeline, symbol, indices, fps, loop);
		@:privateAccess {
			anim.animsMap.set(name, anim.getByName(timeline));
			anim.animsMap.remove(timeline);
		}
	}

	public function measureAnimationBounds():openfl.geom.Rectangle
	{
		measuringBounds = new openfl.geom.Rectangle();
		hasMeasuredLimb = false;
		var skipFilters = anim.metadata.skipFilters;
		anim.metadata.skipFilters = true;
		@:privateAccess parseElement(anim.curInstance, new flixel.math.FlxMatrix(), colorTransform, null, [], scrollFactor);
		anim.metadata.skipFilters = skipFilters;
		var result = measuringBounds;
		measuringBounds = null;
		return result;
	}

	override function drawLimb(limb:flixel.graphics.frames.FlxFrame, matrix:flixel.math.FlxMatrix,
		?transform:openfl.geom.ColorTransform, filterin:Bool = false, ?blend:openfl.display.BlendMode,
		?scroll:FlxPoint, ?targetCameras:Array<FlxCamera>)
	{
		if(measuringBounds == null)
		{
			super.drawLimb(limb, matrix, transform, filterin, blend, scroll, targetCameras);
			return;
		}
		if(limb == null || limb.type == EMPTY) return;
		var local = new flixel.math.FlxMatrix();
		limb.prepareMatrix(local);
		local.concat(matrix);
		var rect = new openfl.geom.Rectangle(0, 0, limb.frame.width, limb.frame.height);
		@:privateAccess rect.__transform(rect, local);
		if(!hasMeasuredLimb) measuringBounds.copyFrom(rect);
		else measuringBounds = measuringBounds.union(rect);
		hasMeasuredLimb = true;
	}

	/** Render another atlas in place of a nested symbol, retaining its layer order and transforms. */
	public function insertSymbol(symbol:String, atlas:PsychFlxAnimate, local:flixel.math.FlxMatrix):Void
	{
		if(symbolInserts == null) symbolInserts = [];
		symbolInserts.set(symbol, {atlas: atlas, local: local, parent: new flixel.math.FlxMatrix(),
			draw: new flixel.math.FlxMatrix(), color: new openfl.geom.ColorTransform()});
	}

	override function parseElement(instance:flxanimate.animate.FlxElement, matrix:flixel.math.FlxMatrix,
		colorFilter:openfl.geom.ColorTransform, ?filterInstance:{?instance:flxanimate.animate.FlxElement} = null,
		?targetCameras:Array<FlxCamera> = null, ?sourceScroll:FlxPoint = null)
	{
		if(measuringBounds == null && symbolInserts != null && instance != null && instance.visible && instance.symbol != null)
		{
			var insert = symbolInserts.get(instance.symbol.name);
			if(insert != null)
			{
				insert.parent.copyFrom(instance.matrix);
				insert.parent.translate(instance.x, instance.y);
				insert.parent.concat(matrix);
				insert.draw.copyFrom(insert.local);
				insert.draw.concat(insert.parent);
				@:privateAccess insert.color.__copyFrom(colorFilter);
				if(instance.symbol.colorEffect != null) insert.color.concat(instance.symbol.colorEffect.c_Transform);
				var child = insert.atlas;
				child.setPosition(x, y);
				child.scale.copyFrom(scale); child.origin.copyFrom(origin); child.offset.copyFrom(offset);
				child.scrollFactor.copyFrom(scrollFactor); child.angle = angle;
				child.cameras = cameras; child.antialiasing = antialiasing; child.shader = shader;
				child.pixelPerfectRender = pixelPerfectRender;
				@:privateAccess child._flashRect.setEmpty();
				child.parseElement(child.anim.curInstance, insert.draw, insert.color, filterInstance, targetCameras, sourceScroll);
				return;
			}
		}
		super.parseElement(instance, matrix, colorFilter, filterInstance, targetCameras, sourceScroll);
	}

	/** Stable FlxSprite-style bounds for an independently timed inserted timeline. */
	public function measureTimelineBounds():openfl.geom.Rectangle
	{
		var previous = anim.curFrame;
		var result:openfl.geom.Rectangle = null;
		for(index in 0...anim.length)
		{
			anim.curFrame = index;
			anim.update(0);
			var bounds = measureAnimationBounds();
			if(bounds.width > 0 && bounds.height > 0) result = result == null ? bounds : result.union(bounds);
		}
		anim.curFrame = previous;
		anim.update(0);
		return result == null ? new openfl.geom.Rectangle() : result;
	}

	public function loadAtlasEx(img:FlxGraphicAsset, pathOrStr:String = null, myJson:Dynamic = null)
	{
		var animJson:AnimAtlas = null;
		if(myJson is String)
		{
			var trimmed:String = Std.string(myJson).trim();
			trimmed = trimmed.substr(trimmed.length - 5).toLowerCase();

			if(trimmed == '.json') myJson = File.getContent(myJson); //is a path
			animJson = cast haxe.Json.parse(_removeBOM(myJson));
		}
		else animJson = cast myJson;

		var isXml:Null<Bool> = null;
		var myData:Dynamic = pathOrStr;

		var trimmed:String = pathOrStr.trim();
		trimmed = trimmed.substr(trimmed.length - 5).toLowerCase();

		if(trimmed == '.json') //Path is json
		{
			myData = File.getContent(pathOrStr);
			isXml = false;
		}
		else if (trimmed.substr(1) == '.xml') //Path is xml
		{
			myData = File.getContent(pathOrStr);
			isXml = true;
		}
		myData = _removeBOM(myData);

		// Automatic if everything else fails
		switch(isXml)
		{
			case true:
				myData = Xml.parse(myData);
			case false:
				myData = haxe.Json.parse(myData);
			case null:
				try
				{
					myData = haxe.Json.parse(myData);
					isXml = false;
					//trace('JSON parsed successfully!');
				}
				catch(e)
				{
					myData = Xml.parse(myData);
					isXml = true;
					//trace('XML parsed successfully!');
				}
		}

		backend.vslice.AnimateAtlas.normalizeMatrices(animJson);
		anim._loadAtlas(animJson);
		if(!isXml) frames = FlxAnimateFrames.fromSpriteMap(cast myData, img);
		else frames = FlxAnimateFrames.fromSparrow(cast myData, img);
		origin = anim.curInstance.symbol.transformationPoint;
	}

	override function draw()
	{
		if(anim.curInstance == null || anim.curSymbol == null) return;
		super.draw();
	}

	override function destroy()
	{
		if(symbolInserts != null) {symbolInserts.clear(); symbolInserts = null;}
		try
		{
			super.destroy();
		}
		catch(e:haxe.Exception)
		{
			anim.curInstance = FlxDestroyUtil.destroy(anim.curInstance);
			anim.stageInstance = FlxDestroyUtil.destroy(anim.stageInstance);
			//anim.metadata = FlxDestroyUtil.destroy(anim.metadata);
			anim.metadata.destroy();
			anim.symbolDictionary = null;
		}
	}

	function _removeBOM(str:String) //Removes BOM byte order indicator
	{
		if (str.charCodeAt(0) == 0xFEFF) str = str.substr(1); //myData = myData.substr(2);
		return str;
	}

	public function pauseAnimation()
	{
		if(anim.curInstance == null || anim.curSymbol == null) return;
		anim.pause();
	}
	public function resumeAnimation()
	{
		if(anim.curInstance == null || anim.curSymbol == null) return;
		anim.play();
	}
}
