package backend;

import backend.vslice.Format;
import backend.Song.SwagSong;
import backend.StageData.StageFile;

typedef VSliceEntry = {
	var mod:String;
	var id:String;
	var alias:String;
	var variation:String;
	var metadataPath:String;
	var chartPath:String;
	var metadata:Dynamic;
}

class VSliceMods
{
	static var songs:Map<String, VSliceEntry> = [];
	public static var issues:Array<String> = [];

	public static function resolve(mod:String, key:String):String
	{
		#if MODS_ALLOWED
		if(mod == null || mod.length == 0) return null;
		var kade = KadeMods.resolve(mod, key);
		if(kade != null) return kade;
		var keys = [key];
		var library = key.indexOf(':');
		var category = key.indexOf('/');
		if(library > category && category >= 0)
		{
			var folder = key.substring(category + 1, library);
			var relative = key.substring(0, category + 1) + key.substr(library + 1);
			keys = [folder + '/' + relative, relative];
		}
		if(key.startsWith('images/gameplay/') || key.startsWith('images/ui/')) keys.push(key.substr(7));
		if(key.startsWith('videos/')) keys.push('videos/' + key);
		for(prefix in ['', 'shared/', 'assets/', 'assets/shared/'])
			for(candidate in keys)
			{
				var path = Paths.mods(mod + '/' + prefix + candidate);
				if(FileSystem.exists(path)) return path;
			}
		#end
		return null;
	}

	static function dataPath(mod:String, category:String, id:String):String
	{
		var legacy = resolve(mod, 'data/$category/$id.json');
		return legacy != null ? legacy : resolve(mod, 'gameplay/$category/$id/' + id.split('/').pop() + '.json');
	}

	static function selectedDataPath(category:String, id:String):String
	{
		var path = dataPath(Mods.currentModDirectory, category, id);
		if(path != null) return path;
		// In the combined browser, a V-Slice fallback must not replace a classic
		// definition with the same ID (including the sandbox's default cast).
		#if MODS_ALLOWED
		if(Mods.debugAllMods && (FileSystem.exists(Paths.getSharedPath('$category/$id.json'))
			|| FileSystem.exists(Paths.modFolders('$category/$id.json')))) return null;
		#end
		for(mod in Mods.getDebugAssetMods())
		{
			path = dataPath(mod, category, id);
			if(path != null) return path;
		}
		return null;
	}

	/** IDs from the selected mod and the optional All Mods editor asset scope. */
	public static function listData(category:String):Array<String>
	{
		var result:Array<String> = [];
		#if MODS_ALLOWED
		var mods = [Mods.currentModDirectory];
		for(mod in Mods.getDebugAssetMods()) if(!mods.contains(mod)) mods.push(mod);
		for(mod in mods)
		for(layout in ['data/' + category, 'gameplay/' + category])
		{
			var root = resolve(mod, layout);
			if(root == null || !FileSystem.isDirectory(root)) continue;
			function visit(directory:String, relative:String):Void
			{
				for(file in FileSystem.readDirectory(directory))
				{
					var path = directory + '/' + file;
					var id = relative + file;
					if(FileSystem.isDirectory(path)) visit(path, id + '/');
					else if(file.endsWith('.json'))
					{
						id = id.substr(0, id.length - 5);
						if(layout.startsWith('gameplay/'))
						{
							id = relative.substr(0, relative.length - 1);
							if(file != id.split('/').pop() + '.json') continue;
						}
						if(id.length > 0 && dataPath(mod, category, id) != null && !result.contains(id)) result.push(id);
					}
				}
			}
			visit(root, '');
		}
		#end
		result.sort(Reflect.compare);
		return result;
	}

	public static function getEntry(song:String):VSliceEntry
		return songs.get(Mods.currentModDirectory + '/' + Paths.formatToSongPath(song));
	public static function entryInMod(song:String, mod:String):VSliceEntry
		return songs.get(mod + '/' + Paths.formatToSongPath(song));

	public static function displayName(song:String, mod:String):String
	{
		var entry = songs.get(mod + '/' + Paths.formatToSongPath(song));
		return entry == null ? KadeMods.displayName(song, mod) : Format.field(entry.metadata, 'songName', entry.id) +
			(entry.variation == '' ? '' : ' (' + entry.variation + ')');
	}

	public static function discover(addWeeks:Bool)
	{
		songs.clear();
		issues = [];
		#if MODS_ALLOWED
		for(mod in Mods.parseList().enabled)
		{
			var seen:Map<String, Bool> = [];
			for(layout in ['data/songs', 'gameplay/songs'])
			{
				var root = resolve(mod, layout);
				if(root == null || !FileSystem.isDirectory(root)) continue;
				var ids = FileSystem.readDirectory(root);
				ids.sort(Reflect.compare);
				for(id in ids)
				{
					var dir = root + '/' + id;
					if(!FileSystem.isDirectory(dir)) continue;
					var files = FileSystem.readDirectory(dir);
					files.sort(Reflect.compare);
					for(file in files)
					{
						var prefix = id + '-metadata';
						if(!file.startsWith(prefix) || !file.endsWith('.json')) continue;
						var suffix = file.substring(prefix.length, file.length - 5);
						if(suffix != '' && !suffix.startsWith('-')) continue;
						var variation = suffix == '' ? '' : suffix.substr(1);
						var alias = Paths.formatToSongPath(id + (variation == '' ? '' : '--' + variation));
						if(seen.exists(alias)) continue;
						try
						{
							var meta = haxe.Json.parse(File.getContent(dir + '/' + file));
							var chartPath = dir + '/' + id + '-chart' + suffix + '.json';
							if(!FileSystem.exists(chartPath)) throw 'Missing V-Slice chart: $chartPath';
							// Discovery reads the small metadata file. The selected chart is parsed in loadChart.
							var difficulties:Array<String> = [];
							var declared = Format.list(Format.field(meta.playData, 'difficulties'));
							if(declared.length == 0) declared = cast backend.vslice.ChartKeys.read(chartPath);
							for(diff in declared)
								if(Std.isOfType(diff, String) && Std.string(diff).length > 0)
								{
									var label = Std.string(diff);
									difficulties.push(label.charAt(0).toUpperCase() + label.substr(1));
								}
							if(difficulties.length == 0) throw 'No playable difficulties in $chartPath';
							var entry:VSliceEntry = {mod: mod, id: id, alias: alias, variation: variation,
								metadataPath: dir + '/' + file, chartPath: chartPath, metadata: meta};
							seen.set(alias, true);
							songs.set(mod + '/' + alias, entry);
							if(!addWeeks) continue;
							var key = 'vslice:' + mod + ':' + alias;
							var week = WeekData.createWeekFile();
							week.songs = [[alias, Format.field(meta.playData.characters, 'opponent', 'face'), [146, 113, 253]]];
							week.weekName = week.storyName = Format.field(meta, 'songName', id);
							week.difficulties = difficulties.join(',');
							week.hideStoryMode = true;
							var data = new WeekData(week, key);
							data.folder = mod;
							WeekData.weeksLoaded.set(key, data);
							WeekData.weeksList.push(key);
						}
						catch(e:Dynamic)
						{
							issues.push('$mod/$id: $e');
							trace('V-Slice discovery: $e');
						}
					}
				}
			}
		}
		#end
	}

	public static function loadChart(jsonInput:String, folder:String):SwagSong
	{
		#if MODS_ALLOWED
		var entry = getEntry(folder);
		if(entry == null || jsonInput == 'events') return null;
		var difficulty = jsonInput == folder ? 'normal' : jsonInput.substr(folder.length + 1);
		var meta = haxe.Json.parse(File.getContent(entry.metadataPath));
		entry.metadata = meta;
		var chart = haxe.Json.parse(File.getContent(entry.chartPath));
		for(key in Reflect.fields(chart.notes))
			if(Paths.formatToSongPath(key) == difficulty) difficulty = key;
		var song:SwagSong = cast Format.chart(chart, meta, difficulty, entry.alias);
		for(side in ['playerVocals', 'opponentVocals'])
			if(Format.list(Reflect.field(meta.playData.characters, side)).length > 1)
				throw 'This V-Slice song uses multiple simultaneous $side tracks. Mix them into one track per side for Jasper.';
		if(resolve(entry.mod, audioKey(entry, null) + '.' + Paths.SOUND_EXT) == null)
			throw 'Missing V-Slice instrumental: ' + audioKey(entry, null);
		for(id in [song.player1, song.player2, song.gfVersion])
			if(id != null && id.length > 0 && id != 'invisible')
			{
				var data = character(id);
				if(data == null)
				{
					if(!Paths.fileExists('characters/$id.json', TEXT)) throw 'Missing V-Slice character "$id". Script-only characters require a Jasper port.';
				}
				else
					for(image in (data.atlas_paths != null ? (cast data.atlas_paths:Array<String>) : (cast data.image:String).split(',')))
						if(!Paths.fileExists('images/$image.png', IMAGE) && !Paths.fileExists('images/$image/Animation.json', TEXT))
							throw 'Missing V-Slice character image: $image';
			}
		var stageFile = stage(song.stage);
		if(stageFile != null && stageFile.objects != null)
			for(object in stageFile.objects)
				if(object.image != null && !Paths.fileExists('images/${object.image}.png', IMAGE)
					&& !(object.type == 'animateAtlas' && Paths.fileExists('images/${object.image}/Animation.json', TEXT)))
					throw 'Missing V-Slice stage image: ${object.image}';
		if(stageFile == null)
		{
			var alias = switch(song.stage) {
				case 'mainStage': 'stage'; case 'spookyMansion': 'spooky'; case 'phillyTrain': 'philly';
				case 'limoRide': 'limo'; case 'mallXmas': 'mall'; case 'mallEvil': 'mallEvil';
				case 'school': 'school'; case 'schoolEvil': 'schoolEvil'; case 'tankmanBattlefield': 'tank';
				default: song.stage;
			};
			if(alias == song.stage && !Paths.fileExists('stages/$alias.json', TEXT))
				throw 'Missing V-Slice stage "${song.stage}". Script-only stages require a Jasper port.';
			song.stage = alias;
		}
		return song;
		#else
		return null;
		#end
	}

	static function audioKey(entry:VSliceEntry, postfix:String):String
	{
		var chars = entry.metadata.playData.characters;
		var instrumental:String = Format.field(chars, 'instrumental', '');
		var name = postfix == null ? 'Inst' + (instrumental == '' ? '' : '-' + instrumental) : 'Voices' + (postfix == '' ? '' : '-' + postfix);
		for(key in ['songs/${entry.id}/$name', 'gameplay/songs/${entry.id}/$name'])
			if(resolve(entry.mod, key + '.' + Paths.SOUND_EXT) != null) return key;
		return 'songs/${entry.id}/$name';
	}

	public static function audio(song:String, postfix:String):String
	{
		var entry = getEntry(song);
		if(entry == null) return null;
		var opponent = false;
		if(postfix != null)
		{
			var chars = entry.metadata.playData.characters;
			if(postfix == 'Player') postfix = Format.field(chars, 'player', 'bf');
			if(postfix == 'Opponent') postfix = Format.field(chars, 'opponent', 'dad');
			var side = postfix == chars.player ? 'playerVocals' : postfix == chars.opponent ? 'opponentVocals' : null;
			opponent = side == 'opponentVocals';
			if(side != null && Reflect.field(chars, side) != null)
			{
				var tracks = Format.list(Reflect.field(chars, side));
				if(tracks.length == 0) return 'songs/${entry.id}/__no_vocals';
				postfix = Std.string(tracks[0]);
			}
			var instrumental:String = Format.field(chars, 'instrumental', '');
			if(instrumental != '')
			{
				var alternate = audioKey(entry, postfix + '-' + instrumental);
				if(resolve(entry.mod, alternate + '.' + Paths.SOUND_EXT) != null) return alternate;
			}
		}
		var selected = audioKey(entry, postfix);
		if(postfix != null && postfix != '' && resolve(entry.mod, selected + '.' + Paths.SOUND_EXT) == null)
		{
			var mixed = audioKey(entry, '');
			if(resolve(entry.mod, mixed + '.' + Paths.SOUND_EXT) != null)
				return opponent ? 'songs/${entry.id}/__no_vocals' : mixed;
		}
		return selected;
	}

	public static function characterExists(id:String):Bool
		return selectedDataPath('characters', id) != null;
	public static function characterFile(id:String):String
		return selectedDataPath('characters', id);

	public static function character(id:String):Dynamic
	{
		#if MODS_ALLOWED
		var path = selectedDataPath('characters', id);
		if(path != null)
		{
			var json = haxe.Json.parse(File.getContent(path));
			return json.assetPath != null ? Format.character(json, id) : objects.Character.normalizeCharacterFile(json, id);
		}
		#end
		return null;
	}

	public static function icon(id:String):String
	{
		#if MODS_ALLOWED
		var path = selectedDataPath('characters', id);
		if(path != null)
			try {return Format.field(haxe.Json.parse(File.getContent(path)).healthIcon, 'id', id);} catch(e:Dynamic) {}
		#end
		return id;
	}

	public static function stage(id:String):StageFile
	{
		#if MODS_ALLOWED
		var path = selectedDataPath('stages', id);
		if(path != null)
		{
			var json = haxe.Json.parse(File.getContent(path));
			return json.characters != null || json.props != null ? cast Format.stage(json) : cast json;
		}
		#end
		return null;
	}

	public static function pack(mod:String):Dynamic
	{
		#if MODS_ALLOWED
		var path = Paths.mods(mod + '/_polymod_meta.json');
		if(FileSystem.exists(path))
		{
			try {
				var meta = haxe.Json.parse(File.getContent(path));
				return {name: Format.field(meta, 'title', mod), runsGlobally: false,
					description: Format.field(meta, 'description', '') + '\nV-Slice data compatibility: songs, characters and stages. HXC scripts, custom note styles and Polymod patches require a port.'};
			} catch(e:Dynamic) {trace('Invalid V-Slice metadata: $e');}
		}
		#end
		return null;
	}
}
