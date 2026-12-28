package objects;

import haxe.ds.ObjectMap;
import flixel.graphics.frames.FlxFrame;

/** Drawing-only culling. Every note still updates and participates in judgments. */
@:access(flixel.FlxCamera)
class NoteGroup extends FlxTypedGroup<Note>
{
	var covered = new ObjectMap<Note, Bool>();
	var layers = new ObjectMap<FlxFrame, Map<String, Note>>();

	override public function draw():Void
	{
		if(!ClientPrefs.data.cullCoveredNotes)
		{
			super.draw();
			return;
		}

		var oldCameras = FlxCamera._defaultCameras;
		if(cameras != null) FlxCamera._defaultCameras = cameras;
		covered.clear();
		layers.clear();
		// Later members are drawn on top. Match the actual arrow silhouette,
		// not its rectangular bounds, which also contain transparent pixels.
		var i = members.length;
		while(i > 0)
		{
			var note = members[--i];
			if(note == null || !note.exists || !note.visible || note.alpha <= 0
				|| note.isSustainNote || note.frame == null || note.clipRect != null || note.useFramePixels
				|| Type.getClass(note) != Note || note.blend != null
				|| (note.shader != null && (note.rgbShader == null || note.shader != note.rgbShader.parent.shader))) continue;

			var frames = layers.get(note.frame);
			if(frames == null)
			{
				frames = new Map<String, Note>();
				layers.set(note.frame, frames);
			}
			var key = [note.x, note.y, note.offset.x, note.offset.y, note.origin.x, note.origin.y,
				note.scale.x, note.scale.y, note.angle, note.scrollFactor.x, note.scrollFactor.y].join(",")
				+ '/' + note.flipX + '/' + note.flipY + '/' + note.antialiasing + '/' + note.pixelPerfectRender;
			var top = frames.get(key);
			if(top != null && sameCameras(note, top)) covered.set(note, true);
			if(note.alpha == 1 && !note.useFramePixels) frames.set(key, note);
		}
		for(note in members)
			if(note != null && note.exists && note.visible && !covered.exists(note)) note.draw();
		FlxCamera._defaultCameras = oldCameras;
		// Avoid retaining notes that gameplay destroys before the next draw.
		covered.clear();
		layers.clear();
	}

	static function sameCameras(a:Note, b:Note):Bool
	{
		var first = a.cameras, second = b.cameras;
		if(first.length != second.length) return false;
		for(i in 0...first.length) if(first[i] != second[i]) return false;
		return true;
	}
}
