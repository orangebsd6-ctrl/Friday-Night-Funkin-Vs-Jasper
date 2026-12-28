package backend;

import flixel.graphics.frames.FlxFrame.FlxFrameAngle;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.graphics.FlxGraphic;
import flixel.math.FlxRect;
import flixel.system.FlxAssets;

import openfl.display.BitmapData;
import openfl.display3D.textures.RectangleTexture;
import openfl.utils.AssetType;
import openfl.utils.Assets as OpenFlAssets;
import openfl.system.System;
import openfl.geom.Rectangle;

import lime.utils.Assets;
import flash.media.Sound;

import haxe.Json;


#if MODS_ALLOWED
import backend.Mods;
#end

@:access(openfl.display.BitmapData)
@:access(flixel.sound.FlxSound)
class Paths
{
	inline public static var SOUND_EXT = #if web "mp3" #else "ogg" #end;
	inline public static var VIDEO_EXT = "mp4";

	public static function excludeAsset(key:String) {
		if (!dumpExclusions.contains(key))
			dumpExclusions.push(key);
	}

	// Keep incoming assets pinned until LoadingState's destination finishes create().
	static var assetCacheSuspended:Bool = false;
	static var assetAccess:Map<String, Float> = [];
	static var assetSequence:Float = 0;

	public static function recordAssetUse(key:String):Void
	{
		if(!localTrackedAssets.contains(key)) localTrackedAssets.push(key);
		assetAccess.set(key, ++assetSequence);
	}

	public static function beginStateAssets(state:flixel.FlxState):Void
	{
		assetCacheSuspended = true;
		if(!Std.isOfType(state, states.LoadingState) && !Std.isOfType(state, PlayState)) localTrackedAssets = [];
	}

	public static function finishStateAssets():Void
	{
		if(Std.isOfType(FlxG.state, states.LoadingState)) return;
		assetCacheSuspended = false;
		trimAssetCache();
		System.gc();
	}

	public static var dumpExclusions:Array<String> = ['assets/shared/music/freakyMenu.$SOUND_EXT'];
	public static var localTrackedAssets:Array<String> = [];

	/** Count only idle cache entries. Live, state-pinned and preloaded assets are never budgeted. */
	public static function trimAssetCache(?limit:Int):Int
	{
		if(assetCacheSuspended) return 0;
		var budget = Std.int(Math.max(0, Math.min(50, limit == null ? ClientPrefs.data.assetlimit : limit)));
		var liveSounds:Array<Sound> = [];
		function protect(sound:flixel.sound.FlxSound):Void
		{
			// Loaded and paused sounds need their data just as much as playing sounds.
			if(sound != null && sound._sound != null && !liveSounds.contains(sound._sound)) liveSounds.push(sound._sound);
		}
		protect(FlxG.sound.music);
		for(sound in FlxG.sound.list.members) protect(sound);
		var idle:Array<{key:String, image:Bool, order:Float}> = [];
		for(key => graphic in currentTrackedAssets)
			if(!localTrackedAssets.contains(key) && !dumpExclusions.contains(key) && graphic != null && graphic.useCount <= 0)
				idle.push({key:key, image:true, order:assetAccess.exists(key) ? assetAccess.get(key) : 0});
		for(key => sound in currentTrackedSounds)
			if(!localTrackedAssets.contains(key) && !dumpExclusions.contains(key) && !liveSounds.contains(sound))
				idle.push({key:key, image:false, order:assetAccess.exists(key) ? assetAccess.get(key) : 0});
		idle.sort(function(a,b) return a.order < b.order ? -1 : a.order > b.order ? 1 : Reflect.compare(a.key,b.key));
		var removed = 0;
		for(i in 0...Std.int(Math.max(0, idle.length - budget)))
		{
			var entry = idle[i];
			if(entry.image)
			{
				var graphic = currentTrackedAssets.get(entry.key);
				currentTrackedAssets.remove(entry.key);
				destroyGraphic(graphic);
			}
			else
			{
				OpenFlAssets.cache.removeSound(entry.key);
				currentTrackedSounds.remove(entry.key);
			}
			assetAccess.remove(entry.key);
			removed++;
		}
		// Explicit preview/cache releases must not leave an ever-growing history map.
		for(key in assetAccess.keys())
			if(!currentTrackedAssets.exists(key) && !currentTrackedSounds.exists(key)) assetAccess.remove(key);
		return removed;
	}

	public static function clearUnusedMemory():Void
	{
		trimAssetCache();
		System.gc();
	}

	@:access(flixel.system.frontEnds.BitmapFrontEnd._cache)
	public static function clearStoredMemory():Void
	{
		for(key => graphic in FlxG.bitmap._cache)
			if(!currentTrackedAssets.exists(key) && graphic != null && graphic.useCount <= 0)
				destroyGraphic(graphic);
		// The destination will mark its own dependencies; eviction waits until create finishes.
		localTrackedAssets = [];
		#if !html5 openfl.Assets.cache.clear("songs"); #end
	}

	public static function freeGraphicsFromMemory()
	{
		var protectedGfx:Array<FlxGraphic> = [];
		function checkForGraphics(spr:Dynamic)
		{
			#if flxanimate
			if(Std.isOfType(spr, objects.Character))
				for(graphic in (cast spr:objects.Character).getAtlasGraphics())
					if(!protectedGfx.contains(graphic)) protectedGfx.push(graphic);
			#end
			try
			{
				var grp:Array<Dynamic> = Reflect.getProperty(spr, 'members');
				if(grp != null)
				{
					//trace('is actually a group');
					for (member in grp)
					{
						checkForGraphics(member);
					}
					return;
				}
			}

			//trace('check...');
			try
			{
				var gfx:FlxGraphic = Reflect.getProperty(spr, 'graphic');
				if(gfx != null)
				{
					protectedGfx.push(gfx);
					//trace('gfx added to the list successfully!');
				}
			}
			//catch(haxe.Exception) {}
		}

		for (member in FlxG.state.members)
			checkForGraphics(member);

		if(FlxG.state.subState != null)
			for (member in FlxG.state.subState.members)
				checkForGraphics(member);

		for (key in currentTrackedAssets.keys())
		{
			// if it is not currently contained within the used local assets
			if (!dumpExclusions.contains(key))
			{
				var graphic:FlxGraphic = currentTrackedAssets.get(key);
				if(graphic != null && graphic.useCount <= 0 && !protectedGfx.contains(graphic))
				{
					destroyGraphic(graphic); // get rid of the graphic
					currentTrackedAssets.remove(key); // and remove the key from local cache map
					assetAccess.remove(key);
					//trace('deleted $key');
				}
			}
		}
	}

	public static function releasePreviewGraphic(graphic:FlxGraphic):Void
	{
		if(graphic == null || graphic.key == null || graphic.useCount > 0 || dumpExclusions.contains(graphic.key)) return;
		if(currentTrackedAssets.get(graphic.key) == graphic)
		{
			currentTrackedAssets.remove(graphic.key);
			assetAccess.remove(graphic.key);
			destroyGraphic(graphic);
		}
	}

	inline static function destroyGraphic(graphic:FlxGraphic)
	{
		// Drop the OpenFL cache reference too, so a later request reloads fresh bitmap data.
		if(graphic != null && graphic.key != null) OpenFlAssets.cache.removeBitmapData(graphic.key);
		// free some gpu memory
		if (graphic != null && graphic.bitmap != null && graphic.bitmap.__texture != null)
			graphic.bitmap.__texture.dispose();
		FlxG.bitmap.remove(graphic);
	}

	static public var currentLevel:String;
	static public function setCurrentLevel(name:String)
		currentLevel = name.toLowerCase();

	public static function getPath(file:String, ?type:AssetType = TEXT, ?parentfolder:String, ?modsAllowed:Bool = true):String
	{
		#if MODS_ALLOWED
		if(modsAllowed)
		{
			var customFile:String = file;
			if (parentfolder != null) customFile = '$parentfolder/$file';

			var modded:String = modFolders(customFile);
			if(FileSystem.exists(modded)) return modded;
		}
		#end

		var library = file.indexOf(':');
		var category = file.indexOf('/');
		if(library > category && category >= 0)
			return getFolderPath(file.substring(0, category + 1) + file.substr(library + 1), file.substring(category + 1, library));

		if (parentfolder != null)
			return getFolderPath(file, parentfolder);

		if (currentLevel != null && currentLevel != 'shared')
		{
			var levelPath = getFolderPath(file, currentLevel);
			if (OpenFlAssets.exists(levelPath, type))
				return levelPath;
		}
		return getSharedPath(file);
	}

	inline static public function getFolderPath(file:String, folder = "shared")
		return 'assets/$folder/$file';

	inline public static function getSharedPath(file:String = '')
		return 'assets/shared/$file';

	inline static public function txt(key:String, ?folder:String)
		return getPath('data/$key.txt', TEXT, folder, true);

	inline static public function xml(key:String, ?folder:String)
		return getPath('data/$key.xml', TEXT, folder, true);

	inline static public function json(key:String, ?folder:String)
		return getPath('data/$key.json', TEXT, folder, true);

	inline static public function shaderFragment(key:String, ?folder:String)
		return getPath('shaders/$key.frag', TEXT, folder, true);

	inline static public function shaderVertex(key:String, ?folder:String)
		return getPath('shaders/$key.vert', TEXT, folder, true);

	inline static public function lua(key:String, ?folder:String)
		return getPath('$key.lua', TEXT, folder, true);

	static public function video(key:String)
	{
		#if MODS_ALLOWED
		var file:String = modsVideo(key);
		if(FileSystem.exists(file)) return file;
		#end
		return 'assets/videos/$key.$VIDEO_EXT';
	}

	inline static public function sound(key:String, ?modsAllowed:Bool = true):Sound
		return returnSound('sounds/$key', modsAllowed);

	static public function music(key:String, ?modsAllowed:Bool = true):Sound
	{
		#if (MODS_ALLOWED && sys)
		var folder = ClientPrefs.data.freakyMenuMod;
		if(modsAllowed && key.toLowerCase() == 'freakymenu' && folder != null && folder != 'Default'
			&& folder != '.' && folder != '..' && !folder.contains('/') && !folder.contains('\\') && !folder.contains(':'))
		{
			var file = mods(folder + '/music/freakyMenu.' + SOUND_EXT);
			if(FileSystem.exists(file) && !FileSystem.isDirectory(file))
			{
				try
				{
					if(!currentTrackedSounds.exists(file)) currentTrackedSounds.set(file, Sound.fromFile(file));
					var selected = currentTrackedSounds.get(file);
					if(selected != null) {recordAssetUse(file); return selected;}
				}
				catch(e:Dynamic) trace('Could not load menu music from $file: $e');
			}
		}
		#end
		return returnSound('music/$key', null, modsAllowed);
	}

	inline static public function inst(song:String, ?modsAllowed:Bool = true):Sound
	{
		var vslice = modsAllowed ? VSliceMods.audio(song, null) : null;
		return vslice != null ? returnSound(vslice, null, true, false) : returnSound('${formatToSongPath(song)}/Inst', 'songs', modsAllowed);
	}

	inline static public function voices(song:String, postfix:String = null, ?modsAllowed:Bool = true):Sound
	{
		var vslice = modsAllowed ? VSliceMods.audio(song, postfix == null ? '' : postfix) : null;
		if(vslice != null) return returnSound(vslice, null, true, false);
		var songKey:String = '${formatToSongPath(song)}/Voices';
		if(postfix != null) songKey += '-' + postfix;
		//trace('songKey test: $songKey');
		return returnSound(songKey, 'songs', modsAllowed, false);
	}

	inline static public function soundRandom(key:String, min:Int, max:Int, ?modsAllowed:Bool = true)
		return sound(key + FlxG.random.int(min, max), modsAllowed);

	public static var currentTrackedAssets:Map<String, FlxGraphic> = [];
	static public function image(key:String, ?parentFolder:String = null, ?allowGPU:Bool = true):FlxGraphic
	{
		key = Language.getFileTranslation('images/$key') + '.png';
		// Different mods (and week libraries) can use the same logical image name.
		var cacheKey = getPath(key, IMAGE, parentFolder, true);
		var bitmap:BitmapData = null;
		if (currentTrackedAssets.exists(cacheKey))
		{
			recordAssetUse(cacheKey);
			return currentTrackedAssets.get(cacheKey);
		}
		return cacheBitmap(key, parentFolder, bitmap, allowGPU, cacheKey);
	}

	public static function cacheBitmap(key:String, ?parentFolder:String = null, ?bitmap:BitmapData, ?allowGPU:Bool = true, ?cacheKey:String):FlxGraphic
	{
		if(cacheKey == null) cacheKey = key;
		if (bitmap == null)
		{
			var file:String = getPath(key, IMAGE, parentFolder, true);
			#if MODS_ALLOWED
			if (FileSystem.exists(file))
				bitmap = BitmapData.fromFile(file);
			else #end if (OpenFlAssets.exists(file, IMAGE))
				bitmap = OpenFlAssets.getBitmapData(file);

			if (bitmap == null)
			{
				trace('Bitmap not found: $file | key: $key');
				return null;
			}
		}

		if (allowGPU && ClientPrefs.data.cacheOnGPU && bitmap.image != null)
		{
			bitmap.lock();
			if (bitmap.__texture == null)
			{
				bitmap.image.premultiplied = true;
				bitmap.getTexture(FlxG.stage.context3D);
			}
			bitmap.getSurface();
			bitmap.disposeImage();
			bitmap.image.data = null;
			bitmap.image = null;
			bitmap.readable = true;
		}

		var graph:FlxGraphic = FlxGraphic.fromBitmapData(bitmap, false, cacheKey);
		graph.persist = true;
		graph.destroyOnNoUse = false;

		currentTrackedAssets.set(cacheKey, graph);
		recordAssetUse(cacheKey);
		return graph;
	}

	inline static public function getTextFromFile(key:String, ?ignoreMods:Bool = false):String
	{
		var path:String = getPath(key, TEXT, null, !ignoreMods);
		#if sys
		return (FileSystem.exists(path)) ? File.getContent(path) : null;
		#else
		return (OpenFlAssets.exists(path, TEXT)) ? Assets.getText(path) : null;
		#end
	}

	inline static public function font(key:String)
	{
		var folderKey:String = Language.getFileTranslation('fonts/$key');
		#if MODS_ALLOWED
		var file:String = modFolders(folderKey);
		if(FileSystem.exists(file)) return file;
		#end
		return 'assets/$folderKey';
	}

	public static function fileExists(key:String, type:AssetType, ?ignoreMods:Bool = false, ?parentFolder:String = null)
	{
		#if MODS_ALLOWED
		if(!ignoreMods)
		{
			var modKey:String = key;
			if(parentFolder == 'songs') modKey = 'songs/$key';
			if(FileSystem.exists(modFolders(modKey))) return true;

			for(mod in Mods.getGlobalMods())
				if (FileSystem.exists(mods('$mod/$modKey')))
					return true;

			if (FileSystem.exists(mods(Mods.currentModDirectory + '/' + modKey)) || FileSystem.exists(mods(modKey)))
				return true;
		}
		#end
		var path = getPath(key, type, parentFolder, false);
		#if sys
		if(FileSystem.exists(path)) return !FileSystem.isDirectory(path);
		#end
		return OpenFlAssets.exists(path, type);
	}

	static public function getAtlas(key:String, ?parentFolder:String = null, ?allowGPU:Bool = true):FlxAtlasFrames
	{
		var useMod = false;
		var imageLoaded:FlxGraphic = image(key, parentFolder, allowGPU);

		var myXml:Dynamic = getPath('images/$key.xml', TEXT, parentFolder, true);
		if(OpenFlAssets.exists(myXml) #if MODS_ALLOWED || (FileSystem.exists(myXml) && (useMod = true)) #end )
		{
			#if MODS_ALLOWED
			return FlxAtlasFrames.fromSparrow(imageLoaded, (useMod ? File.getContent(myXml) : myXml));
			#else
			return FlxAtlasFrames.fromSparrow(imageLoaded, myXml);
			#end
		}
		else
		{
			var myJson:Dynamic = getPath('images/$key.json', TEXT, parentFolder, true);
			if(OpenFlAssets.exists(myJson) #if MODS_ALLOWED || (FileSystem.exists(myJson) && (useMod = true)) #end )
			{
				#if MODS_ALLOWED
				return FlxAtlasFrames.fromTexturePackerJson(imageLoaded, (useMod ? File.getContent(myJson) : myJson));
				#else
				return FlxAtlasFrames.fromTexturePackerJson(imageLoaded, myJson);
				#end
			}
		}
		return getPackerAtlas(key, parentFolder);
	}
	
	static public function getMultiAtlas(keys:Array<String>, ?parentFolder:String = null, ?allowGPU:Bool = true):FlxAtlasFrames
	{
		
		var parentFrames:FlxAtlasFrames = Paths.getAtlas(keys[0].trim());
		if(keys.length > 1)
		{
			var original:FlxAtlasFrames = parentFrames;
			parentFrames = new FlxAtlasFrames(parentFrames.parent);
			parentFrames.addAtlas(original, true);
			for (i in 1...keys.length)
			{
				var extraFrames:FlxAtlasFrames = Paths.getAtlas(keys[i].trim(), parentFolder, allowGPU);
				if(extraFrames != null)
					parentFrames.addAtlas(extraFrames, true);
			}
		}
		return parentFrames;
	}

	inline static public function getSparrowAtlas(key:String, ?parentFolder:String = null, ?allowGPU:Bool = true):FlxAtlasFrames
	{
		if(key.contains('psychic')) trace(key, parentFolder, allowGPU);
		var imageLoaded:FlxGraphic = image(key, parentFolder, allowGPU);
		#if MODS_ALLOWED
		var xmlExists:Bool = false;

		var xml:String = modsXml(key);
		if(FileSystem.exists(xml)) xmlExists = true;

		return FlxAtlasFrames.fromSparrow(imageLoaded, (xmlExists ? File.getContent(xml) : getPath(Language.getFileTranslation('images/$key') + '.xml', TEXT, parentFolder)));
		#else
		return FlxAtlasFrames.fromSparrow(imageLoaded, getPath(Language.getFileTranslation('images/$key') + '.xml', TEXT, parentFolder));
		#end
	}

	inline static public function getPackerAtlas(key:String, ?parentFolder:String = null, ?allowGPU:Bool = true):FlxAtlasFrames
	{
		var imageLoaded:FlxGraphic = image(key, parentFolder, allowGPU);
		#if MODS_ALLOWED
		var txtExists:Bool = false;
		
		var txt:String = modsTxt(key);
		if(FileSystem.exists(txt)) txtExists = true;

		return FlxAtlasFrames.fromSpriteSheetPacker(imageLoaded, (txtExists ? File.getContent(txt) : getPath(Language.getFileTranslation('images/$key') + '.txt', TEXT, parentFolder)));
		#else
		return FlxAtlasFrames.fromSpriteSheetPacker(imageLoaded, getPath(Language.getFileTranslation('images/$key') + '.txt', TEXT, parentFolder));
		#end
	}

	inline static public function getAsepriteAtlas(key:String, ?parentFolder:String = null, ?allowGPU:Bool = true):FlxAtlasFrames
	{
		var imageLoaded:FlxGraphic = image(key, parentFolder, allowGPU);
		#if MODS_ALLOWED
		var jsonExists:Bool = false;

		var json:String = modsImagesJson(key);
		if(FileSystem.exists(json)) jsonExists = true;

		return FlxAtlasFrames.fromTexturePackerJson(imageLoaded, (jsonExists ? File.getContent(json) : getPath(Language.getFileTranslation('images/$key') + '.json', TEXT, parentFolder)));
		#else
		return FlxAtlasFrames.fromTexturePackerJson(imageLoaded, getPath(Language.getFileTranslation('images/$key') + '.json', TEXT, parentFolder));
		#end
	}

	inline static public function formatToSongPath(path:String) {
		final invalidChars = ~/[~&;:<>#\s]/g;
		final hideChars = ~/[.,'"%?!]/g;

		return hideChars.replace(invalidChars.replace(path, '-'), '').trim().toLowerCase();
	}

	public static var currentTrackedSounds:Map<String, Sound> = [];
	public static function returnSound(key:String, ?path:String, ?modsAllowed:Bool = true, ?beepOnNull:Bool = true)
	{
		var file:String = getPath(Language.getFileTranslation(key) + '.$SOUND_EXT', SOUND, path, modsAllowed);

		//trace('precaching sound: $file');
		if(!currentTrackedSounds.exists(file))
		{
			#if sys
			if(FileSystem.exists(file))
				currentTrackedSounds.set(file, Sound.fromFile(file));
			#else
			if(OpenFlAssets.exists(file, SOUND))
				currentTrackedSounds.set(file, OpenFlAssets.getSound(file));
			#end
			else if(beepOnNull)
			{
				trace('SOUND NOT FOUND: $key, PATH: $path');
				FlxG.log.error('SOUND NOT FOUND: $key, PATH: $path');
				return FlxAssets.getSound('flixel/sounds/beep');
			}
		}
		recordAssetUse(file);
		return currentTrackedSounds.get(file);
	}

	#if MODS_ALLOWED
	inline static public function mods(key:String = '')
		return 'mods/' + key;

	inline static public function modsJson(key:String)
		return modFolders('data/' + key + '.json');

	inline static public function modsVideo(key:String)
		return modFolders('videos/' + key + '.' + VIDEO_EXT);

	inline static public function modsSounds(path:String, key:String)
		return modFolders(path + '/' + key + '.' + SOUND_EXT);

	inline static public function modsImages(key:String)
		return modFolders('images/' + key + '.png');

	inline static public function modsXml(key:String)
		return modFolders('images/' + key + '.xml');

	inline static public function modsTxt(key:String)
		return modFolders('images/' + key + '.txt');

	inline static public function modsImagesJson(key:String)
		return modFolders('images/' + key + '.json');

	static public function modFolders(key:String)
	{
		var skinAsset=backend.CharacterSkins.resolve(key);if(skinAsset!=null)return skinAsset;
		if(Mods.currentModDirectory != null && Mods.currentModDirectory.length > 0)
		{
			var fileToCheck:String = VSliceMods.resolve(Mods.currentModDirectory, key);
			if(fileToCheck != null)
				return fileToCheck;
		}

		for(mod in Mods.getGlobalMods())
		{
			var fileToCheck:String = VSliceMods.resolve(mod, key);
			if(fileToCheck != null)
				return fileToCheck;
		}
		if(Mods.isDebugAssetKey(key)) for(mod in Mods.getDebugAssetMods())
		{
			var fileToCheck = VSliceMods.resolve(mod, key);
			if(fileToCheck != null) return fileToCheck;
		}
		return 'mods/' + key;
	}
	#end

	#if flxanimate
	public static function loadAnimateAtlas(spr:FlxAnimate, folderOrImg:Dynamic, spriteJson:Dynamic = null, animationJson:Dynamic = null)
	{
		var changedAnimJson = false;
		var changedAtlasJson = false;
		var changedImage = false;
		
		if(spriteJson != null)
		{
			changedAtlasJson = true;
			spriteJson = File.getContent(spriteJson);
		}

		if(animationJson != null) 
		{
			changedAnimJson = true;
			animationJson = File.getContent(animationJson);
		}

		// is folder or image path
		if(Std.isOfType(folderOrImg, String))
		{
			var originalPath:String = folderOrImg;
			for (i in 0...10)
			{
				var st:String = '$i';
				if(i == 0) st = '';

				if(!changedAtlasJson)
				{
					spriteJson = getTextFromFile('images/$originalPath/spritemap$st.json');
					if(spriteJson != null)
					{
						//trace('found Sprite Json');
						changedImage = true;
						changedAtlasJson = true;
						folderOrImg = image('$originalPath/spritemap$st');
						break;
					}
				}
				else if(fileExists('images/$originalPath/spritemap$st.png', IMAGE))
				{
					//trace('found Sprite PNG');
					changedImage = true;
					folderOrImg = image('$originalPath/spritemap$st');
					break;
				}
			}

			if(!changedImage)
			{
				//trace('Changing folderOrImg to FlxGraphic');
				changedImage = true;
				folderOrImg = image(originalPath);
			}

			if(!changedAnimJson)
			{
				//trace('found Animation Json');
				changedAnimJson = true;
				animationJson = getTextFromFile('images/$originalPath/Animation.json');
			}
		}

		//trace(folderOrImg);
		//trace(spriteJson);
		//trace(animationJson);
		spr.loadAtlasEx(folderOrImg, spriteJson, animationJson);
	}
	#end
}
