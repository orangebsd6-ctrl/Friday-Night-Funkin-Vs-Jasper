package backend.vslice;

using StringTools;

class Format
{
	public static function field(value:Dynamic, key:String, fallback:Dynamic = null):Dynamic
		return value != null && Reflect.field(value, key) != null ? Reflect.field(value, key) : fallback;

	public static function number(value:Dynamic, fallback:Float = 0):Float
	{
		var result = value == null ? Math.NaN : Std.parseFloat(Std.string(value));
		return Math.isFinite(result) ? result : fallback;
	}

	public static function pair(value:Dynamic, x:Float = 0, y:Float = 0):Array<Float>
		return Std.isOfType(value, Array) && value.length >= 2 ? [number(value[0], x), number(value[1], y)] : [x, y];

	public static function list(value:Dynamic):Array<Dynamic>
		return Std.isOfType(value, Array) ? cast value : [];

	public static function chart(chart:Dynamic, metadata:Dynamic, difficulty:String, id:String):Dynamic
	{
		if(metadata == null || metadata.playData == null) throw 'V-Slice song $id has no playData.';
		if(field(metadata, 'timeFormat', 'ms') != 'ms') throw 'V-Slice song $id uses an unsupported time format.';
		var source:Dynamic = field(chart.notes, difficulty);
		if(!Std.isOfType(source, Array)) throw 'V-Slice song $id has no "$difficulty" chart.';
		var notes = list(source).copy();
		notes.sort(function(a, b) return Reflect.compare(number(a.t), number(b.t)));
		var changes = list(metadata.timeChanges).copy();
		changes.sort(function(a, b) return Reflect.compare(number(a.t), number(b.t)));
		if(changes.length == 0 || number(changes[0].bpm) <= 0) throw 'V-Slice song $id has no valid starting tempo.';
		var bpm = number(changes[0].bpm);
		var timeline:Array<Dynamic> = [{t: 0.0, bpm: bpm, b: 0.0}];
		for(change in changes)
		{
			var time = number(change.t);
			var tempo = number(change.bpm, bpm);
			if(tempo <= 0 || time < 0) throw 'V-Slice song $id has an invalid tempo change.';
			var previous = timeline[timeline.length - 1];
			var beat = number(change.b, previous.b + (time - previous.t) * previous.bpm / 60000);
			var item = {t: time, bpm: tempo, b: beat};
			if(time == previous.t) timeline[timeline.length - 1] = item;
			else timeline.push(item);
		}
		bpm = timeline[0].bpm;
		var end:Float = 0;
		for(note in notes)
		{
			if(note.t == null || !Math.isFinite(number(note.t, Math.NaN)) || note.d == null ||
				number(note.d) != Math.floor(number(note.d)) || note.d < 0 || note.d > 7)
				throw 'V-Slice song $id contains an invalid note.';
			end = Math.max(end, number(note.t) + Math.max(0, number(note.l)));
		}
		var events:Array<Dynamic> = [];
		for(event in list(chart.events))
		{
			end = Math.max(end, number(event.t));
			events.push([number(event.t), [['V-Slice Event', Std.string(event.e), haxe.Json.stringify(event.v)]]]);
		}
		events.sort(function(a, b) return Reflect.compare(a[0], b[0]));
		var sections:Array<Dynamic> = [];
		var time:Float = 0;
		var changeIndex = 0;
		var noteIndex = 0;
		while(time <= end || sections.length == 0)
		{
			if(sections.length > 100000) throw 'V-Slice song $id exceeds the supported chart length.';
			while(changeIndex + 1 < timeline.length && timeline[changeIndex + 1].t <= time + 0.00001) changeIndex++;
			var tempo:Float = timeline[changeIndex].bpm;
			var next = time + 240000 / tempo;
			if(changeIndex + 1 < timeline.length) next = Math.min(next, timeline[changeIndex + 1].t);
			var section:Dynamic = {sectionNotes: [], sectionBeats: (next - time) * tempo / 60000,
				mustHitSection: true, gfSection: false, altAnim: false, bpm: tempo, changeBPM: true};
			while(noteIndex < notes.length && number(notes[noteIndex].t) < next)
			{
				var note = notes[noteIndex++];
				var kind:String = field(note, 'k', '');
				if(kind == 'normal') kind = '';
				if(kind == 'alt') kind = 'Alt Animation';
				if(kind == 'noanim') kind = 'No Animation';
				var converted:Array<Dynamic> = [number(note.t), Std.int(note.d), Math.max(0, number(note.l)), kind];
				// Keep V-Slice note parameters through editing, saving and sustain generation.
				if(Std.isOfType(note.p, Array)) converted.push(note.p);
				section.sectionNotes.push(converted);
			}
			sections.push(section);
			time = next;
		}
		var characters = metadata.playData.characters;
		var speed = number(field(chart.scrollSpeed, difficulty, field(chart.scrollSpeed, 'default', 1)), 1);
		return {song: id, notes: sections, events: events, bpm: bpm, needsVoices: true, speed: speed > 0 ? speed : 1,
			offset: number(field(metadata.offsets, 'instrumental')), player1: field(characters, 'player', 'bf'),
			player2: field(characters, 'opponent', 'dad'), gfVersion: field(characters, 'girlfriend', ''),
			stage: field(metadata.playData, 'stage', 'mainStage'), format: 'psych_v1_vslice',
			vsliceTimeChanges: timeline, vsliceNoteStyle: field(metadata.playData, 'noteStyle', 'funkin'),
			vslicePlayerVocalOffset: vocalOffset(metadata, 'player'), vsliceOpponentVocalOffset: vocalOffset(metadata, 'opponent')};
	}

	static function vocalOffset(metadata:Dynamic, role:String):Float
	{
		var characters = metadata.playData.characters;
		var tracks = list(field(characters, role + 'Vocals'));
		var id = tracks.length > 0 ? Std.string(tracks[0]) : Std.string(field(characters, role));
		return number(field(field(metadata.offsets, 'vocals'), id));
	}

	public static function animations(source:Dynamic):Array<Dynamic>
	{
		return [for(anim in list(source)) {anim: Std.string(anim.name), name: field(anim, 'prefix', anim.name),
			fps: Std.int(number(anim.frameRate, 24)), loop: field(anim, 'looped', false),
			indices: list(anim.frameIndices), offsets: pair(anim.offsets),
			assetPath: field(anim, 'assetPath', anim.asset), animType: field(anim, 'animType', 'framelabel'), renderType: anim.renderType}];
	}

	public static function character(data:Dynamic, id:String):Dynamic
	{
		var render:String = field(data, 'renderType', 'sparrow');
		if(['sparrow', 'packer', 'multisparrow', 'animateatlas', 'multianimateatlas'].indexOf(render) < 0)
			throw 'V-Slice character $id uses unsupported renderer "$render".';
		if(data.assetPath == null) throw 'V-Slice character $id has no assetPath.';
		var assets:Array<String> = [data.assetPath];
		for(anim in list(data.animations))
		{
			var asset:String = field(anim, 'assetPath', anim.asset);
			if(asset != null && !assets.contains(asset)) assets.push(asset);
		}
		var animate = render == 'animateatlas' || render == 'multianimateatlas';
		return {image: animate ? assets[0] : assets.join(','), atlas_paths: animate ? assets : null,
			render_type: render, scale: number(data.scale, 1), sing_duration: number(data.singTime, 8),
			healthicon: field(data.healthIcon, 'id', id), position: pair(data.offsets), camera_position: pair(data.cameraOffsets),
			flip_x: field(data, 'flipX', false), no_antialiasing: field(data, 'isPixel', false), healthbar_colors: [161, 161, 161],
			vocals_file: id, animations: animations(data.animations), vslice: true,
			danceEvery: number(data.danceEvery, 1), startingAnimation: data.startingAnimation,
			_editor_isPlayer: field(data, '_editor_isPlayer', null)};
	}

	public static function stage(data:Dynamic):Dynamic
	{
		var objects:Array<Dynamic> = [];
		for(prop in list(data.props))
		{
			var anims = animations(prop.animations);
			var animType:String = field(prop, 'animType', 'sparrow');
			if(anims.length > 0 && animType != 'sparrow' && animType != 'packer' && animType != 'animateatlas')
				throw 'V-Slice stage prop ${prop.name} uses unsupported renderer "$animType".';
			var pos = pair(prop.position);
			var size = Std.isOfType(prop.scale, Array) ? pair(prop.scale, 1, 1) : [number(prop.scale, 1), number(prop.scale, 1)];
			var solid = StringTools.startsWith(Std.string(prop.assetPath), '#');
			objects.push({name: 'vslice_' + prop.name, type: solid ? 'square' : animType == 'animateatlas' ? 'animateAtlas' : anims.length > 0 ? 'animatedSprite' : 'sprite',
				x: pos[0], y: pos[1], image: solid ? null : prop.assetPath, animations: anims, firstAnimation: prop.startingAnimation,
				antialiasing: prop.isPixel != true, flipX: field(prop, 'flipX', false), flipY: field(prop, 'flipY', false),
				scale: size, scroll: pair(prop.scroll, 1, 1), color: solid ? prop.assetPath : field(prop, 'color', 'FFFFFF'),
				alpha: number(prop.alpha, 1), angle: number(prop.angle), filters: 3, blend: prop.blend, atlasSettings: prop.atlasSettings,
				zIndex: number(prop.zIndex), danceEvery: number(prop.danceEvery)});
		}
		var characters = data.characters;
		for(role in ['gf', 'dad', 'bf'])
			objects.push({name: role == 'bf' ? 'boyfriend' : role, type: role == 'bf' ? 'boyfriend' : role,
				zIndex: number(field(field(characters, role), 'zIndex'), role == 'gf' ? 100 : role == 'dad' ? 200 : 300)});
		objects.sort(function(a, b) return Reflect.compare(a.zIndex, b.zIndex));
		return {directory: '', defaultZoom: number(data.cameraZoom, 0.9), stageUI: 'normal',
			boyfriend: pair(field(field(characters, 'bf'), 'position'), 989.5, 885),
			opponent: pair(field(field(characters, 'dad'), 'position'), 335, 885),
			girlfriend: pair(field(field(characters, 'gf'), 'position'), 751.5, 787),
			camera_boyfriend: pair(field(field(characters, 'bf'), 'cameraOffsets')),
			camera_opponent: pair(field(field(characters, 'dad'), 'cameraOffsets')),
			camera_girlfriend: pair(field(field(characters, 'gf'), 'cameraOffsets')),
			hide_girlfriend: false, camera_speed: 1, objects: objects, vslice: true, vsliceCharacters: characters};
	}
}
