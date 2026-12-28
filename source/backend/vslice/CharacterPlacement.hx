package backend.vslice;

import objects.Character;

/** V-Slice stage positions are feet anchors, independent of the chart's format. */
class CharacterPlacement
{
	public static function place(character:Character, data:Dynamic, groupX:Float = 0, groupY:Float = 0):Void
	{
		var stageScale = Format.number(Format.field(data, 'scale'), 1);
		if(stageScale <= 0) stageScale = 1;
		var scale = character.jsonScale * stageScale;
		var offsetX = character.offset.x, offsetY = character.offset.y;
		character.scale.set(scale, scale);
		character.updateHitbox();
		// updateHitbox sets Flixel's centering offset; retain the authored animation offset.
		character.offset.set(offsetX, offsetY);
		var width = character.positioningWidth * scale;
		var height = character.positioningHeight * scale;
		// Psych's position array adjusts a legacy top-left stage slot. It is not a
		// V-Slice global offset, so it must not be added to an imported feet anchor.
		var globalX = character.isVSlice ? character.positionArray[0] * scale : 0;
		var globalY = character.isVSlice ? character.positionArray[1] * scale : 0;
		character.setPosition(groupX + globalX - width / 2, groupY + globalY - height);
		character.vsliceCameraOrigin = [width / 2, height / 2];
		character.alpha = FlxMath.bound(Format.number(Format.field(data, 'alpha'), 1), 0, 1);
		character.angle = Format.number(Format.field(data, 'angle'));
	}

	public static inline function focusX(character:Character, stageOffset:Array<Float>):Float
		return character.x + (character.vsliceCameraOrigin != null ? character.vsliceCameraOrigin[0] : character.width / 2)
			+ character.cameraPosition[0] + stageOffset[0];
	public static inline function focusY(character:Character, stageOffset:Array<Float>):Float
		return character.y + (character.vsliceCameraOrigin != null ? character.vsliceCameraOrigin[1] : character.height / 2)
			+ character.cameraPosition[1] + stageOffset[1];
}
