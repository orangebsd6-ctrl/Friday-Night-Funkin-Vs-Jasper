package backend;

import backend.Song.SwagSong;

typedef KadeSongEntry = {
	var mod:String;
	var id:String;
	var name:String;
	var icon:String;
	var charts:Map<String, String>;
}

/** Read-only compatibility for the assets directory shipped with Kade builds. */
class KadeMods
{
	static var packs:Map<String, Bool> = [];
	static var roots:Map<String, Array<String>> = [];
	static var resolved:Map<String, String> = [];
	static var songs:Map<String, KadeSongEntry> = [];
	public static var issues:Array<String> = [];

	public static function reset():Void
	{
		packs.clear(); roots.clear(); resolved.clear(); songs.clear(); issues = [];
	}

	public static function active(mod:String):Bool
	{
		#if MODS_ALLOWED
		if(mod == null || mod == '') return false;
		if(packs.exists(mod)) return packs.get(mod);
		var found = false;
		for(root in ['assets/preload/data', 'assets/data'])
		{
			var dir = Paths.mods(mod + '/' + root);
			if(!FileSystem.exists(dir) || !FileSystem.isDirectory(dir)) continue;
			if(FileSystem.exists(dir + '/freeplaySonglist.txt')) {found = true; break;}
			for(base in [dir, dir + '/songs'])
			{
				if(!FileSystem.exists(base) || !FileSystem.isDirectory(base)) continue;
				for(id in FileSystem.readDirectory(base))
					if(FileSystem.isDirectory(base + '/' + id))
						for(file in FileSystem.readDirectory(base + '/' + id))
							if(isChartName(file, id)) {found = true; break;}
			}
		}
		packs.set(mod, found);
		return found;
		#else
		return false;
		#end
	}

	static function isChartName(file:String, id:String):Bool
	{
		file = file.toLowerCase(); id = id.toLowerCase();
		return file.endsWith('.json') && (file == id + '.json' || file.startsWith(id + '-'))
			&& !file.endsWith('-metadata.json') && !file.endsWith('-chart.json');
	}

	#if MODS_ALLOWED
	/** Case-correct paths also work when a Windows pack is used on Linux. */
	static function existing(path:String):String
	{
		if(FileSystem.exists(path)) return path;
		var slash = path.lastIndexOf('/');
		if(slash < 0) return null;
		var parent = existing(path.substr(0, slash));
		if(parent == null || !FileSystem.isDirectory(parent)) return null;
		var name = path.substr(slash + 1).toLowerCase();
		for(file in FileSystem.readDirectory(parent)) if(file.toLowerCase() == name) return parent + '/' + file;
		return null;
	}

	static function libraries(mod:String):Array<String>
	{
		if(roots.exists(mod)) return roots.get(mod);
		var result = ['assets/shared/', 'assets/preload/', 'assets/'];
		var dir = Paths.mods(mod + '/assets');
		if(FileSystem.exists(dir))
		{
			var names = FileSystem.readDirectory(dir); names.sort(Reflect.compare);
			for(name in names)
				if(!['shared', 'preload', 'data', 'images', 'music', 'sounds', 'songs', 'fonts', 'videos'].contains(name)
					&& FileSystem.isDirectory(dir + '/' + name)) result.push('assets/' + name + '/');
		}
		roots.set(mod, result); return result;
	}
	#end

	public static function resolve(mod:String, key:String):String
	{
		#if MODS_ALLOWED
		if(!active(mod)) return null;
		var cacheKey = mod + '|' + Paths.currentLevel + '|' + key;
		if(resolved.exists(cacheKey)) return resolved.get(cacheKey);
		var requested:String = null;
		var colon = key.indexOf(':'); var slash = key.indexOf('/');
		if(colon > slash && slash >= 0)
		{
			requested = key.substring(slash + 1, colon);
			key = key.substr(0, slash + 1) + key.substr(colon + 1);
		}
		var keys = [key];
		// Discovery retains the real spelling and suffix of each chart file.
		if(key.startsWith('data/') && key.endsWith('.json') && key.split('/').length == 3)
		{
			var parts = key.split('/'); var data = entry(parts[1], mod);
			var name = parts[2].substr(0, parts[2].length - 5);
			var diff = name == parts[1] ? 'normal' : name.substr(parts[1].length + 1);
			if(data != null && data.charts.exists(diff) && !FileSystem.exists(Paths.mods(mod + '/' + key)))
			{
				var path = data.charts.get(diff); resolved.set(cacheKey, path); return path;
			}
		}
		if(key.startsWith('data/') && !key.startsWith('data/songs/') && key.split('/').length == 3)
			keys.push('data/songs/' + key.substr(5));
		if(key.startsWith('images/characters/')) keys.push('images/' + key.substr(18));
		if(key.startsWith('songs/') && key.endsWith('.ogg'))
		{
			var parts = key.split('/');
			if(parts.length == 3)
			{
				var track = parts[2].toLowerCase();
				if(track == 'inst.ogg' || track == 'voices.ogg')
				{
					var suffix = track == 'inst.ogg' ? '_Inst.ogg' : '_Voices.ogg';
					keys.push('music/' + parts[1] + suffix);
					keys.push('songs/' + parts[1] + suffix);
				}
			}
		}
		var prefixes = ['', 'shared/']; // explicit Jasper overrides win
		if(requested != null) prefixes.push('assets/' + requested + '/');
		if(Paths.currentLevel != null && Paths.currentLevel != '' && Paths.currentLevel != 'shared')
			prefixes.push('assets/' + Paths.currentLevel + '/');
		for(prefix in libraries(mod)) if(!prefixes.contains(prefix)) prefixes.push(prefix);
		var result:String = null;
		for(prefix in prefixes)
		{
			for(candidate in keys)
			{
				result = existing(Paths.mods(mod + '/' + prefix + candidate));
				if(result != null) break;
			}
			if(result != null) break;
		}
		resolved.set(cacheKey, result); return result;
		#else
		return null;
		#end
	}

	public static function entry(song:String, ?mod:String):KadeSongEntry
		return songs.get((mod == null ? Mods.currentModDirectory : mod) + '/' + Paths.formatToSongPath(song));

	public static function displayName(song:String, mod:String):String
	{
		var data = entry(song, mod); return data == null ? song : data.name;
	}

	public static function discover(addWeeks:Bool):Void
	{
		#if MODS_ALLOWED
		for(mod in Mods.parseList().enabled)
		{
			if(!active(mod)) continue;
			var order:Array<String> = [];
			var labels:Map<String, String> = []; var icons:Map<String, String> = [];
			var list = resolve(mod, 'data/freeplaySonglist.txt');
			if(list != null)
				for(line in File.getContent(list).split('\n'))
				{
					var parts = line.trim().split(':'); var id = Paths.formatToSongPath(parts[0]);
					if(id == '' || id.startsWith('#')) continue;
					if(!order.contains(id)) order.push(id);
					labels.set(id, parts[0]); if(parts.length > 1) icons.set(id, parts[1]);
				}
			for(layout in ['assets/preload/data', 'assets/preload/data/songs', 'assets/data', 'assets/data/songs'])
			{
				var root = Paths.mods(mod + '/' + layout);
				if(!FileSystem.exists(root) || !FileSystem.isDirectory(root)) continue;
				var ids = FileSystem.readDirectory(root); ids.sort(Reflect.compare);
				for(folder in ids)
				{
					var dir = root + '/' + folder; if(!FileSystem.isDirectory(dir)) continue;
					var id = Paths.formatToSongPath(folder);
					var data = entry(id, mod);
					var files = FileSystem.readDirectory(dir); files.sort(Reflect.compare);
					for(file in files)
					{
						if(!isChartName(file, folder)) continue;
						var suffix = file.substring(folder.length, file.length - 5).toLowerCase();
						if(suffix == '-events' || suffix.startsWith('-metadata') || suffix.startsWith('-chart')) continue;
						if(data == null)
						{
							data = {mod: mod, id: id, name: labels.exists(id) ? labels.get(id) : folder,
								icon: icons.exists(id) ? icons.get(id) : 'face', charts: []};
							var meta = dir + '/_meta.json';
							if(FileSystem.exists(meta)) try
							{
								var json = haxe.Json.parse(File.getContent(meta));
								if(Std.isOfType(json.name, String)) data.name = json.name;
							} catch(_:Dynamic) {}
							songs.set(mod + '/' + id, data); if(!order.contains(id)) order.push(id);
						}
						var diff = suffix == '' ? 'normal' : suffix.substr(1);
						if(!data.charts.exists(diff)) data.charts.set(diff, dir + '/' + file);
					}
				}
			}
			if(!addWeeks) continue;
			for(id in order)
			{
				var data = entry(id, mod); if(data == null || VSliceMods.entryInMod(id, mod) != null) continue;
				var alreadyListed = false;
				for(week in WeekData.weeksLoaded)
					if(week.folder == mod) for(row in week.songs) if(Paths.formatToSongPath(row[0]) == id) alreadyListed = true;
				if(alreadyListed) continue;
				var diffs:Array<String> = [for(diff in data.charts.keys()) diff];
				diffs.sort(function(a, b) {
					var ranks = ['easy', 'normal', 'hard']; var x = ranks.indexOf(a); var y = ranks.indexOf(b);
					return x >= 0 || y >= 0 ? (x < 0 ? 3 : x) - (y < 0 ? 3 : y) : Reflect.compare(a, b);
				});
				var key = 'kade:' + mod + ':' + id; var file = WeekData.createWeekFile();
				file.songs = [[id, data.icon, [146, 113, 253]]]; file.weekName = file.storyName = data.name;
				file.difficulties = [for(diff in diffs) diff.charAt(0).toUpperCase() + diff.substr(1)].join(',');
				file.hideStoryMode = true;
				var week = new WeekData(file, key); week.folder = mod;
				WeekData.weeksLoaded.set(key, week); WeekData.weeksList.push(key);
			}
		}
		#end
	}

	/** KE1 notes store an alt-animation boolean, not a Psych note-type ID. */
	public static function normalizeSong(song:Dynamic):Void
	{
		if(song == null || song.notes == null) return;
		var ke1 = song.chartVersion == 'KE1' || song.songId != null || song.eventObjects != null;
		if(!ke1 && Std.isOfType(song.format, String) && StringTools.startsWith(song.format, 'psych_v1')) return;
		if(!ke1 && !active(Mods.currentModDirectory)) return;
		if(ke1 && song.songId != null && song.songId != '') song.song = song.songId;
		else if(song.song == null) song.song = song.songName;
		if(song.gfVersion == null) song.gfVersion = song.player3 == null ? 'gf' : song.player3;
		var changes:Array<Dynamic> = [];
		if(song.eventObjects != null)
			for(event in (cast song.eventObjects:Array<Dynamic>))
				if(event.type == 'BPM Change' && number(event.position, -1) >= 0 && number(event.value, 0) > 0)
					changes.push({b: number(event.position, 0), bpm: number(event.value, 100)});
		var beat:Float = 0;
		var keys = MultiKey.count(song);
		for(section in (cast song.notes:Array<Dynamic>))
		{
			if(section.sectionBeats == null) section.sectionBeats = number(section.lengthInSteps, 16) / 4;
			if(number(section.sectionBeats, 0) <= 0) section.sectionBeats = 4;
			if(section.changeBPM == true && number(section.bpm, 0) > 0)
				changes.push({b: beat, bpm: number(section.bpm, 100)});
			if(section.sectionNotes != null) for(note in (cast section.sectionNotes:Array<Dynamic>))
			{
				if(note == null || note.length < 2 || note[1] < 0) continue;
				var lane = number(note[1], -1);
				if(lane != Math.floor(lane) || lane < 0 || lane >= keys * 2)
					throw 'Kade chart uses lane ${note[1]} outside its $keys-key layout. This mod encodes custom mechanics in its notes; port those notes to Jasper note types and set keyCount explicitly.';
				var player = note[1] < keys ? section.mustHitSection == true : section.mustHitSection != true;
				var alt = note[3] == true || (player ? section.playerAltAnim == true : section.CPUAltAnim == true || section.altAnim == true);
				if(Std.isOfType(note[3], Bool) || note[3] == null) note[3] = alt ? 'Alt Animation' : '';
				else if(alt && note[3] == '') note[3] = 'Alt Animation';
			}
			section.altAnim = false; // already assigned per side; don't alternate both singers
			beat += section.sectionBeats;
		}
		if(changes.length > 0)
		{
			haxe.ds.ArraySort.sort(changes, function(a, b) return Reflect.compare(a.b, b.b));
			var timing:Array<Dynamic> = [{b: 0.0, t: 0.0, bpm: number(song.bpm, 100)}];
			for(change in changes)
			{
				var previous = timing[timing.length - 1];
				var t = previous.t + (change.b - previous.b) * 60000 / previous.bpm;
				if(change.b == previous.b) {previous.bpm = change.bpm; continue;}
				timing.push({b: change.b, t: t, bpm: change.bpm});
			}
			song.bpm = timing[0].bpm; song.kadeTimeChanges = timing;
		}
	}

	static function number(value:Dynamic, fallback:Float):Float
	{
		var n = Std.parseFloat(Std.string(value)); return Math.isFinite(n) ? n : fallback;
	}

	/** A missing hardcoded definition must not silently become BF or an empty stage. */
	public static function validateSong(song:SwagSong):Void
	{
		if(!active(Mods.currentModDirectory)) return;
		for(id in [song.player1, song.player2, song.gfVersion])
			if(id != null && id != '' && id != 'invisible' && VSliceMods.characterFile(id) == null
				&& !Paths.fileExists('characters/$id.json', TEXT))
				throw 'Kade character "$id" has no JSON definition. Its animations and offsets were compiled into the original game. Add a Jasper characters/$id.json (or a Kade data/characters/$id.json) to this mod.';
		if(song.stage != null && song.stage != '' && !Paths.fileExists('stages/${song.stage}.json', TEXT)
			&& VSliceMods.stage(song.stage) == null)
			throw 'Kade stage "${song.stage}" needs a Jasper stage definition and script. The original executable\'s Haxe stage code is not contained in the assets folder.';
	}

	public static function character(json:Dynamic, id:String):Dynamic
	{
		if(json == null || !Std.isOfType(json.asset, String) || json.image != null) return json;
		var animations:Array<Dynamic> = [];
		if(json.animations != null) for(anim in (cast json.animations:Array<Dynamic>))
			animations.push({anim: anim.name, name: anim.prefix, fps: Std.int(number(anim.frameRate, 24)),
				loop: anim.looped == true, indices: anim.frameIndices, offsets: anim.offsets == null ? [0, 0] : anim.offsets,
				flipX: anim.flipX == true, flipY: anim.flipY == true});
		var color = Std.parseInt('0x' + (json.barColor == null ? '50a5eb' : Std.string(json.barColor).replace('#', '')));
		if(color == null) color = 0x50a5eb;
		return {image: json.asset, animations: animations, scale: number(json.scale, 1), sing_duration: number(json.singDuration, 4),
			position: json.position == null ? [0, PlayerRoster.isPlayable(json, id) ? 350 : 0] : json.position, camera_position: [0, 0],
			healthicon: json.healthicon == null ? id : json.healthicon, healthbar_colors: [(color >> 16) & 255, (color >> 8) & 255, color & 255],
			flip_x: json.flipX == true, no_antialiasing: json.antialiasing == false, vocals_file: '',
			startingAnimation: json.startingAnim, _editor_isPlayer: json._editor_isPlayer};
	}

	public static function pack(mod:String):Dynamic
	{
		if(!active(mod)) return null;
		var title = mod; var description = '';
		#if MODS_ALLOWED
		var path = Paths.mods(mod + '/_polymod_meta.json');
		if(FileSystem.exists(path)) try
		{
			var json = haxe.Json.parse(File.getContent(path));
			if(json.title != null) title = json.title; if(json.description != null) description = json.description + '\n';
		} catch(_:Dynamic) {}
		#end
		return {name: title, runsGlobally: false, description: description +
			'Kade assets pack: charts, audio, replacement assets and JSON characters. Custom stages, characters and mechanics compiled into the original executable need a Jasper port. See docs/KadeMods.md.'};
	}
}
