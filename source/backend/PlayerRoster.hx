package backend;

import objects.Character;
import backend.vslice.Format;

typedef PlayerEntry = {
	var key:String;
	var name:String;
	var character:String;
	var mod:String;
	var icon:String;
	var file:String;
}

class PlayerRoster
{
	#if (android || ios)
	@:native("playerPageSize")
	#end
	public static inline var PAGE_SIZE:Int = 9;
	public static var entries:Array<PlayerEntry> = [];
	static var allEntries:Array<PlayerEntry> = [];
	/** The same initial checkbox value used by the character editor for legacy files. */
	public static function defaultPlayable(id:String):Bool
	{
		return (id == 'bf' || id.startsWith('bf-') || id.endsWith('-player') || id.endsWith('-playable') || id.endsWith('-dead'))
			&& !id.endsWith('-opponent') && !id.startsWith('gf-') && !id.endsWith('-gf') && id != 'gf';
	}
	public static function isPlayable(data:Dynamic, id:String):Bool
		return data._editor_isPlayer != null ? data._editor_isPlayer == true : defaultPlayable(id);
	public static function selectionArt(entry:PlayerEntry):String
		return entry == null ? 'locked' : entry.mod == '' && entry.character == 'bf' ? 'bf' :
			entry.mod == '' && (entry.character == 'pico' || entry.character == 'pico-playable') ? 'pico' : 'custom';
	public static function pageCount(count:Int):Int return Std.int(Math.ceil(Math.max(0, count) / PAGE_SIZE));
	public static function page(items:Array<PlayerEntry>, index:Int):Array<PlayerEntry>
		return index < 0 ? [] : items.slice(index * PAGE_SIZE, (index + 1) * PAGE_SIZE);

	public static function refresh():Array<PlayerEntry>
	{
		entries = [{key: '', name: 'Song character', character: '', mod: '', icon: 'face', file: ''}];
		allEntries = [entries[0]];
		#if MODS_ALLOWED
		var mods = [''].concat(Mods.parseList().enabled);
		for(mod in mods)
		{
			var seen:Map<String, Bool> = [];
			for(layout in ['data/characters', 'gameplay/characters', 'characters'])
			{
				var dir = mod == '' ? Paths.getSharedPath(layout) : VSliceMods.resolve(mod, layout);
				if(dir == null || !FileSystem.exists(dir) || !FileSystem.isDirectory(dir)) continue;
				function visit(folder:String, relative:String):Void
				{
				var names = FileSystem.readDirectory(folder);
				names.sort(Reflect.compare);
				for(name in names)
				{
					var file = folder + '/' + name;
					if(FileSystem.isDirectory(file)) {visit(file, relative + name + '/'); continue;}
					if(!name.endsWith('.json')) continue;
					var id = relative + name.substr(0, name.length - 5);
					if(layout == 'gameplay/characters' && relative != '')
					{
						id = relative.substr(0, relative.length - 1);
						if(name != id.split('/').pop() + '.json') continue;
					}
					if(id == null || seen.exists(id)) continue;
					try
					{
						var data = haxe.Json.parse(File.getContent(file));
						if(data.image == null && data.assetPath == null && data.file == null && data.asset == null) continue;
						if(Format.list(data.animations).length == 0) continue;
						seen.set(id, true);
						var entry:PlayerEntry = {key: mod + '/' + id, name: Format.field(data, 'displayName', Format.field(data, 'name', id)),
							character: id, mod: mod, file: file,
							icon: Format.field(data, 'healthicon', Format.field(data.healthIcon, 'id', id))};
						allEntries.push(entry);
						if(isPlayable(data, id)) entries.push(entry);
					}
					catch(e:Dynamic) {trace('Skipping invalid player $file: $e');}
				}
				}
				visit(dir, '');
			}
		}
		#end
		return entries;
	}

	public static function get(key:String):PlayerEntry
	{
		if(allEntries.length == 0) refresh();
		// Editors must still be able to open a character whose playable checkbox is off.
		for(entry in allEntries) if(entry.key == key) return entry;
		return entries[0];
	}
	public static function selectedPlayable():PlayerEntry
	{
		if(entries.length == 0) refresh();
		for(entry in entries) if(entry.key != '' && entry.key == ClientPrefs.data.selectedPlayer) return entry;
		for(entry in entries) if(entry.key == '/bf') return entry;
		return entries.length > 1 ? entries[1] : null;
	}

	public static function inMod<T>(mod:String, action:Void->T):T
	{
		var previous = Mods.currentModDirectory;
		Mods.currentModDirectory = mod;
		try
		{
			var result = action();
			Mods.currentModDirectory = previous;
			return result;
		}
		catch(e:Dynamic) {Mods.currentModDirectory = previous; throw e;}
	}

	public static function data(entry:PlayerEntry):Dynamic
	{
		var json:Dynamic = haxe.Json.parse(File.getContent(entry.file));
		return json.assetPath != null ? Format.character(json, entry.character) : Character.normalizeCharacterFile(json, entry.character);
	}

	public static function createGameplayCharacter(original:String):Character
	{
		if(!ClientPrefs.data.characterSelect || PlayState.isStoryMode) return new Character(0, 0, original, true);
		var entry = selectedPlayable();
		if(entry == null) return new Character(0, 0, original, true);
		try {return inMod(entry.mod, () -> new Character(0, 0, entry.character, true));}
		catch(e:Dynamic) {trace('Could not load selected player: $e'); return new Character(0, 0, original, true);}
	}

	public static function save(id:String, name:String, source:Dynamic, mod:String):String
	{
		#if MODS_ALLOWED
		if(!~/^[a-z0-9][a-z0-9_-]*$/.match(id)) throw 'Use lowercase letters, numbers, hyphens or underscores for the player ID.';
		if(Format.list(source.animations).length == 0) throw 'Add at least one animation before saving.';
		var json = haxe.Json.parse(haxe.Json.stringify(source));
		var root = Paths.mods('player-characters/');
		var images:Array<String> = json.atlas_paths != null ? cast json.atlas_paths : (cast json.image:String).split(',');
		for(anim in Format.list(json.animations)) if(anim.assetPath != null && !images.contains(anim.assetPath)) images.push(anim.assetPath);
		var mapped:Map<String, String> = [];
		inMod(mod, function()
		{
			for(index => image in images)
			{
				var destination = 'players/$id/atlas$index';
				var path = Paths.getPath('images/$image/Animation.json', TEXT);
				if(FileSystem.exists(path))
				{
					var folder = haxe.io.Path.directory(path);
					FileSystem.createDirectory(root + 'images/' + destination);
					for(file in FileSystem.readDirectory(folder))
						if(!FileSystem.isDirectory(folder + '/' + file) && ~/\.(json|png|xml|txt)$/.match(file.toLowerCase()))
							copyAsset(folder + '/' + file, root + 'images/' + destination + '/' + file);
				}
				else
				{
					path = Paths.getPath('images/$image.png', IMAGE);
					if(!FileSystem.exists(path)) throw 'Sprite image was not found: $image';
					FileSystem.createDirectory(root + 'images/players/' + id);
					copyAsset(path, root + 'images/' + destination + '.png');
					for(ext in ['xml', 'txt', 'json'])
					{
						var sidecar = Paths.getPath('images/$image.$ext', TEXT);
						if(FileSystem.exists(sidecar)) copyAsset(sidecar, root + 'images/' + destination + '.' + ext);
					}
				}
				mapped.set(image, destination);
			}
			for(iconPath in ['icons/' + json.healthicon, 'icons/icon-' + json.healthicon])
			{
				var path = Paths.getPath('images/$iconPath.png', IMAGE);
				if(FileSystem.exists(path))
				{
					FileSystem.createDirectory(root + 'images/icons');
					copyAsset(path, root + 'images/icons/player-' + id + '.png');
					json.healthicon = 'player-' + id;
					break;
				}
			}
			return true;
		});
		json.image = [for(image in (cast json.image:String).split(',')) mapped.get(image)].join(',');
		if(json.atlas_paths != null) json.atlas_paths = [for(image in (cast json.atlas_paths:Array<String>)) mapped.get(image)];
		for(anim in Format.list(json.animations)) if(anim.assetPath != null) anim.assetPath = mapped.get(anim.assetPath);
		json.displayName = name.trim().length > 0 ? name.trim() : id;
		json._editor_isPlayer = true;
		FileSystem.createDirectory(root + 'characters');
		File.saveContent(root + 'characters/$id.json', haxe.Json.stringify(json, null, '\t'));
		if(!FileSystem.exists(root + 'pack.json')) File.saveContent(root + 'pack.json', '{"name":"Custom Players","description":"Characters saved in the Player Editor.","runsGlobally":false}');
		Mods.updatedOnState = false;
		refresh();
		return root + 'characters/$id.json';
		#else
		throw 'Saving custom players requires mod support.';
		#end
	}

	static function copyAsset(source:String, destination:String):Void
	{
		if(FileSystem.fullPath(source).toLowerCase() == FileSystem.fullPath(destination).toLowerCase()) return;
		File.copy(source, destination);
	}
}
