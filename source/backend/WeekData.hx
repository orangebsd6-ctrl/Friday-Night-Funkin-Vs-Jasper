package backend;

import lime.utils.Assets;
import openfl.utils.Assets as OpenFlAssets;
import haxe.Json;

typedef WeekFile =
{
	// JSON variables
	var songs:Array<Dynamic>;
	var weekCharacters:Array<String>;
	var weekBackground:String;
	var weekBefore:String;
	var storyName:String;
	var weekName:String;
	var startUnlocked:Bool;
	var hiddenUntilUnlocked:Bool;
	var hideStoryMode:Bool;
	var hideFreeplay:Bool;
	var difficulties:String;
}

class WeekData {
	public static var weeksLoaded:Map<String, WeekData> = new Map<String, WeekData>();
	public static var weeksList:Array<String> = [];
	static var legacyCounts:Map<String,Int> = [];
	public var folder:String = '';

	// JSON variables
	public var songs:Array<Dynamic>;
	public var weekCharacters:Array<String>;
	public var weekBackground:String;
	public var weekBefore:String;
	public var storyName:String;
	public var weekName:String;
	public var startUnlocked:Bool;
	public var hiddenUntilUnlocked:Bool;
	public var hideStoryMode:Bool;
	public var hideFreeplay:Bool;
	public var difficulties:String;

	public var fileName:String;
	public var assetName:String;

	public static function createWeekFile():WeekFile {
		var weekFile:WeekFile = {
			songs: [["Bopeebo", "face", [146, 113, 253]], ["Fresh", "face", [146, 113, 253]], ["Dad Battle", "face", [146, 113, 253]]],
			#if BASE_GAME_FILES
			weekCharacters: ['dad', 'bf', 'gf'],
			#else
			weekCharacters: ['bf', 'bf', 'gf'],
			#end
			weekBackground: 'stage',
			weekBefore: 'tutorial',
			storyName: 'Your New Week',
			weekName: 'Custom Week',
			startUnlocked: true,
			hiddenUntilUnlocked: false,
			hideStoryMode: false,
			hideFreeplay: false,
			difficulties: ''
		};
		return weekFile;
	}

	// HELP: Is there any way to convert a WeekFile to WeekData without having to put all variables there manually? I'm kind of a noob in haxe lmao
	public function new(weekFile:WeekFile, fileName:String) {
		// here ya go - MiguelItsOut
		for (field in Reflect.fields(weekFile))
			if(Reflect.fields(this).contains(field)) // Reflect.hasField() won't fucking work :/
				Reflect.setProperty(this, field, Reflect.getProperty(weekFile, field));

		this.fileName = fileName;
		this.assetName = fileName;
	}

	public static function reloadWeekFiles(isStoryMode:Null<Bool> = false)
	{
		KadeMods.reset();weeksList=[];weeksLoaded.clear();legacyCounts=[];
		var seen:Map<String,Bool>=[];
		#if MODS_ALLOWED
		var roots=[{path:Paths.mods(),mod:''},{path:Paths.getSharedPath(),mod:''}];
		for(mod in Mods.parseList().enabled)
		{
			var path=VSliceMods.resolve(mod,'weeks');
			if(path!=null && FileSystem.isDirectory(path))roots.push({path:path+'/',mod:mod});
		}
		for(root in roots)
		{
			var dir=root.path+'weeks/';
			if(root.mod!='')dir=root.path;
			if(!FileSystem.exists(dir) || !FileSystem.isDirectory(dir))continue;
			var order:Array<String>=[];
			var list=dir+'weekList.txt';
			if(FileSystem.exists(list))for(line in File.getContent(list).split('\n'))
			{
				var id=line.trim();if(id!='' && !id.startsWith('#') && !order.contains(id))order.push(id);
			}
			var names=FileSystem.readDirectory(dir);names.sort(Reflect.compare);
			for(name in names)if(name.endsWith('.json') && !FileSystem.isDirectory(dir+name))
			{
				var id=name.substr(0,name.length-5);if(!order.contains(id))order.push(id);
			}
			for(id in order)
			{
				if(id.contains('/') || id.contains('\\') || id=='..')continue;
				var key=root.mod==''?id:'mod:'+root.mod+':'+id;
				if(seen.exists(key))continue;
				var data=getWeekFile(dir+id+'.json');if(data==null)continue;
				seen.set(key,true);legacyCounts.set(id,legacyCounts.exists(id)?legacyCounts.get(id)+1:1);
				if(isStoryMode!=null && (isStoryMode?data.hideStoryMode:data.hideFreeplay))continue;
				var week=new WeekData(data,id);week.folder=root.mod;week.fileName=key;
				if(root.mod!='' && week.weekBefore!='' && FileSystem.exists(dir+week.weekBefore+'.json'))week.weekBefore='mod:'+root.mod+':'+week.weekBefore;
				weeksLoaded.set(key,week);weeksList.push(key);
			}
		}
		#else
		for(id in CoolUtil.coolTextFile(Paths.getSharedPath('weeks/weekList.txt')))
		{
			var data=getWeekFile(Paths.getSharedPath('weeks/'+id+'.json'));
			if(data!=null && (isStoryMode==null || !(isStoryMode?data.hideStoryMode:data.hideFreeplay))) {weeksLoaded.set(id,new WeekData(data,id));weeksList.push(id);}
		}
		#end
		VSliceMods.discover(isStoryMode!=true);KadeMods.discover(isStoryMode!=true);
	}

	private static function getWeekFile(path:String):WeekFile {
		var rawJson:String = null;
		#if MODS_ALLOWED
		if(FileSystem.exists(path)) {
			rawJson = File.getContent(path);
		}
		#else
		if(OpenFlAssets.exists(path)) {
			rawJson = Assets.getText(path);
		}
		#end

		if(rawJson != null && rawJson.length > 0) {
			try
			{
				var data:Dynamic=tjson.TJSON.parse(rawJson);
				if(!Std.isOfType(data.songs,Array))return null;
				var valid:Array<Dynamic>=[];
				for(row in (cast data.songs:Array<Dynamic>))if(Std.isOfType(row,Array) && row.length>0 && Std.isOfType(row[0],String) && Std.string(row[0]).trim()!='')
				valid.push([row[0],row.length>1 && row[1]!=null?row[1]:'face',row.length>2 && row[2]!=null?row[2]:[146,113,253],
					row.length>3 && Std.isOfType(row[3],String) ? row[3] : null]);
				if(valid.length==0)return null;data.songs=valid;
				var defaults:Dynamic=createWeekFile();for(field in Reflect.fields(defaults))if(Reflect.field(data,field)==null)Reflect.setField(data,field,Reflect.field(defaults,field));
				return cast data;
			}
			catch(e:Dynamic){trace('Skipping invalid week '+path+': '+e);return null;}
		}
		return null;
	}

	//   FUNCTIONS YOU WILL PROBABLY NEVER NEED TO USE

	/** Read old progress only when a bare week ID identifies one installed week. */
	public static function legacyWeekId(key:String):String
	{
		var week=weeksLoaded.get(key);if(week==null || week.folder=='' || week.fileName==week.assetName)return null;
		return legacyCounts.get(week.assetName)==1?week.assetName:null;
	}
	public static function weekComplete(key:String):Bool
	{
		var completed=states.StoryMenuState.weekCompleted;
		if(completed.exists(key))return completed.get(key);
		var legacy=legacyWeekId(key);return legacy!=null && completed.exists(legacy) && completed.get(legacy);
	}
	//To use on PlayState.hx or Highscore stuff
	public static function getWeekFileName():String {
		return weeksList[PlayState.storyWeek];
	}

	//Used on LoadingState, nothing really too relevant
	public static function getCurrentWeek():WeekData {
		return weeksLoaded.get(weeksList[PlayState.storyWeek]);
	}

	public static function setDirectoryFromWeek(?data:WeekData = null) {
		Mods.currentModDirectory = '';
		if(data != null && data.folder != null && data.folder.length > 0) {
			Mods.currentModDirectory = data.folder;
		}
	}
}
