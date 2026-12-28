package backend.vslice;

import objects.Character;
import objects.Note;

/** Native adapters for V-Slice note kinds with authored singer parameters. */
class NoteKinds
{
	public static function routes(kind:String, params:Array<Dynamic>, direction:Int, miss:Bool = false):Array<{role:Int, animation:String}>
	{
		var result:Array<{role:Int, animation:String}> = [];
		if(kind != 'qt-go-go-go-note' || direction < 0 || direction > 3) return result;
		for(role => key in ['cg5Sing', 'qtSing', 'ironSing'])
		{
			var value = 0;
			for(param in Format.list(params)) if(param.n == key) {value = Std.int(Format.number(param.v)); break;}
			if(value <= 0) continue;
			var suffix = role == 0 ? (value == 1 ? '-lipsync' : '') : switch(value)
			{
				case 2: '-beautiful';
				case 3: '-cool';
				case 4: role == 2 && direction == 1 && !miss ? '-go' : '-cool';
				default: '';
			};
			result.push({role: role, animation: 'sing' + ['LEFT', 'DOWN', 'UP', 'RIGHT'][direction] + (miss ? 'miss' : '') + suffix});
		}
		return result;
	}

	public static function play(character:Character, animation:String, sustain:Bool = false):Bool
	{
		if(character == null) return false;
		if(!character.hasAnimation(animation))
		{
			// A character may only supply its normal pose for a requested variant.
			animation = animation.split('-')[0];
			if(!character.hasAnimation(animation)) return false;
		}
		if(sustain && character.hasAnimation(animation + '-hold')) animation += '-hold';
		if(!sustain || character.getAnimationName() != animation) character.playAnim(animation, true);
		character.holdTimer = 0;
		return true;
	}

	public static function hit(note:Note, characters:Array<Character>, miss:Bool = false):Void
	{
		for(route in routes(note.noteType, note.vsliceParams, note.singData, miss))
			play(characters[route.role], route.animation, note.isSustainNote);
	}
}
